import {onSchedule} from "firebase-functions/v2/scheduler";
import * as logger from "firebase-functions/logger";
import * as admin from "firebase-admin";

admin.initializeApp();
const db = admin.firestore();

/**
 * Minimum KES variance before we bother reminding.
 */
const MIN_VARIANCE_ALERT = 500;

/**
 * Time zone for scheduling.
 */
const TIMEZONE = "Africa/Nairobi";

/**
 * Get start and end of "today" for the function runtime.
 * Because the Cloud Scheduler uses the same time zone,
 * this corresponds to the local calendar day in Nairobi.
 *
 * @return {{start: Date, end: Date}} Start (inclusive) and end (exclusive).
 */
function getTodayRange(): {start: Date; end: Date} {
  const now = new Date();
  const start = new Date(now);
  start.setHours(0, 0, 0, 0);

  const end = new Date(start);
  end.setDate(end.getDate() + 1);

  return {start, end};
}

/**
 * Check whether a Firestore Timestamp / Date-like value
 * falls within the given range [start, end).
 *
 * @param {unknown} dateValue Firestore Timestamp or date-like.
 * @param {Date} start Inclusive start of range.
 * @param {Date} end Exclusive end of range.
 * @return {boolean} True if date is inside the range.
 */
function isInRange(dateValue: unknown, start: Date, end: Date): boolean {
  if (!dateValue) {
    return false;
  }

  let d: Date;

  // Firestore Timestamp has a toDate() method
  if (
    typeof (dateValue as admin.firestore.Timestamp).toDate === "function"
  ) {
    d = (dateValue as admin.firestore.Timestamp).toDate();
  } else {
    d = new Date(dateValue as string);
  }

  return d >= start && d < end;
}

interface DriverUserInfo {
  driverId: string;
  userId: string;
  name: string;
  fcmTokens: string[];
}

interface DriverDaily {
  marginToday: number;
  expensesToday: number;
  bankingToday: number;
}

/**
 * Helper to get or create daily aggregation object per driver.
 *
 * @param {Record<string, DriverDaily>} map Aggregation map.
 * @param {string} driverId Driver document ID.
 * @return {DriverDaily} Aggregated daily record for driver.
 */
function getOrCreateDriverDaily(
  map: Record<string, DriverDaily>,
  driverId: string,
): DriverDaily {
  if (!map[driverId]) {
    map[driverId] = {
      marginToday: 0,
      expensesToday: 0,
      bankingToday: 0,
    };
  }
  return map[driverId];
}
/**
 * Load all admin/office users and return their FCM tokens (deduplicated).
 *
 * @return {Promise<string[]>} All FCM tokens for admin/office users.
 */
async function getAdminTokens(): Promise<string[]> {
  const tokensSet = new Set<string>();

  try {
    // Adjust roles here if you use different role names
    const roles = ["admin", "office"];
    const usersSnap = await db
      .collection("users")
      .where("role", "in", roles)
      .get();

    usersSnap.forEach((doc) => {
      const data = doc.data() as admin.firestore.DocumentData;
      if (!data.fcmTokens) {
        return;
      }
      if (Array.isArray(data.fcmTokens)) {
        (data.fcmTokens as string[]).forEach((t) => tokensSet.add(t));
      } else if (typeof data.fcmTokens === "string") {
        tokensSet.add(data.fcmTokens as string);
      }
    });
  } catch (e) {
    logger.error("Error loading admin tokens", e);
  }

  return Array.from(tokensSet);
}

/**
 * Load all drivers into a map for quick name lookup.
 *
 * @return {Promise<Record<string, string>>} Map of driverId -> driver name.
 */
async function getDriversMap(): Promise<Record<string, string>> {
  const map: Record<string, string> = {};

  try {
    const snap = await db.collection("drivers").get();
    snap.forEach((doc) => {
      const data = doc.data() as admin.firestore.DocumentData;
      const fullName = (data.fullName as string | undefined) ?? doc.id;
      map[doc.id] = fullName;
    });
  } catch (e) {
    logger.error("Error loading drivers map", e);
  }

  return map;
}

/**
 * Daily Banking Reminder
 *
 * Runs every day at 17:30 Africa/Nairobi.
 * For each driver:
 *  - Sum today's trip margin (sales - cost or stored margin).
 *  - Sum today's expenses.
 *  - Sum today's banking.
 *  => expected = margin - expenses.
 *  If expected > 0 and (expected - banking) >= MIN_VARIANCE_ALERT,
 *  send a notification to that driver's FCM tokens.
 *
 * @return {Promise<void>} A promise resolved when processing is complete.
 */
export const dailyBankingReminder = onSchedule(
  {
    schedule: "30 17 * * *",
    timeZone: TIMEZONE,
  },
  async (): Promise<void> => {
    logger.info("Running dailyBankingReminder...");

    const {start, end} = getTodayRange();

    const driverUsers: Record<string, DriverUserInfo[]> = {};
    const driverDaily: Record<string, DriverDaily> = {};

    // ------------------------------------------------------------------------
    // 1) Load driver-linked users and their FCM tokens
    // ------------------------------------------------------------------------
    try {
      const usersSnap = await db
        .collection("users")
        .where("driverId", "!=", null)
        .get();

      usersSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const driverId = data.driverId as string | undefined;
        const name =
          (data.name as string | undefined) ??
          (data.email as string | undefined) ??
          "Driver";
        const tokens = Array.isArray(data.fcmTokens) ?
          (data.fcmTokens as string[]) :
          [];

        if (!driverId || tokens.length === 0) {
          return;
        }

        if (!driverUsers[driverId]) {
          driverUsers[driverId] = [];
        }

        driverUsers[driverId].push({
          driverId,
          userId: doc.id,
          name,
          fcmTokens: tokens,
        });
      });

      if (Object.keys(driverUsers).length === 0) {
        logger.info("No driver users with FCM tokens found.");
      }
    } catch (e) {
      logger.error("Error loading users for dailyBankingReminder", e);
      return;
    }

    // ------------------------------------------------------------------------
    // 2) Aggregate trips, expenses, banking for "today"
    // ------------------------------------------------------------------------
    try {
      // 2a) Trips → margin
      const tripsSnap = await db.collection("trips").get();
      tripsSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const date = data.date;
        const driverId = data.driverId as string | undefined;

        if (!driverId) {
          return;
        }
        if (!isInRange(date, start, end)) {
          return;
        }

        const costRaw = data.costPrice;
        const salesRaw = data.salesPrice;
        const marginRaw = data.margin;

        const cost =
          typeof costRaw === "number" ?
            costRaw :
            parseFloat(String(costRaw ?? 0));
        const sales =
          typeof salesRaw === "number" ?
            salesRaw :
            parseFloat(String(salesRaw ?? 0));

        const margin =
          typeof marginRaw === "number" ? marginRaw : sales - cost;

        const agg = getOrCreateDriverDaily(driverDaily, driverId);
        agg.marginToday += margin;
      });

      // 2b) Expenses
      const expensesSnap = await db.collection("expenses").get();
      expensesSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const date = data.date;
        const driverId = data.driverId as string | undefined;

        if (!driverId) {
          return;
        }
        if (!isInRange(date, start, end)) {
          return;
        }

        const amountRaw = data.amount;
        const amount =
          typeof amountRaw === "number" ?
            amountRaw :
            parseFloat(String(amountRaw ?? 0));

        const agg = getOrCreateDriverDaily(driverDaily, driverId);
        agg.expensesToday += amount;
      });

      // 2c) Banking
      const bankingSnap = await db.collection("banking").get();
      bankingSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const date = data.date;
        const driverId = data.driverId as string | undefined;

        if (!driverId) {
          return;
        }
        if (!isInRange(date, start, end)) {
          return;
        }

        const amountRaw = data.amount;
        const amount =
          typeof amountRaw === "number" ?
            amountRaw :
            parseFloat(String(amountRaw ?? 0));

        const agg = getOrCreateDriverDaily(driverDaily, driverId);
        agg.bankingToday += amount;
      });
    } catch (e) {
      logger.error("Error aggregating daily data", e);
      return;
    }

    // ------------------------------------------------------------------------
    // 3) Compute variance and build FCM messages
    // ------------------------------------------------------------------------
    const messages: admin.messaging.MulticastMessage[] = [];

    for (const driverId of Object.keys(driverDaily)) {
      const agg = driverDaily[driverId];
      const usersForDriver = driverUsers[driverId];

      if (!usersForDriver || usersForDriver.length === 0) {
        continue;
      }

      const expected = agg.marginToday - agg.expensesToday;
      const banking = agg.bankingToday;

      if (expected <= 0) {
        // No positive expected banking
        continue;
      }

      const short = expected - banking;

      if (short < MIN_VARIANCE_ALERT) {
        // Small variance or fully banked
        continue;
      }

      const tokensSet = new Set<string>();
      let displayName = "Driver";

      for (const user of usersForDriver) {
        if (user.name) {
          displayName = user.name;
        }
        user.fcmTokens.forEach((token) => tokensSet.add(token));
      }

      const tokens = Array.from(tokensSet);
      if (tokens.length === 0) {
        continue;
      }

      const title = "Daily Banking Reminder";
      const body =
        "Hi " +
        displayName +
        ", your expected banking for today is KES " +
        expected.toFixed(0) +
        ", but only KES " +
        banking.toFixed(0) +
        " has been recorded. Short by KES " +
        short.toFixed(0) +
        ". Please remember to bank and update TSMS.";

      messages.push({
        tokens,
        notification: {
          title,
          body,
        },
        data: {
          type: "daily_banking_reminder",
          driverId,
          expected: expected.toFixed(0),
          banking: banking.toFixed(0),
          short: short.toFixed(0),
        },
      });
    }

    if (messages.length === 0) {
      logger.info(
        "No drivers with significant under-banking today. Nothing to notify.",
      );
      return;
    }

    // ------------------------------------------------------------------------
    // 4) Send messages
    // ------------------------------------------------------------------------
    try {
      for (const msg of messages) {
        const res = await admin.messaging().sendEachForMulticast(msg);
        logger.info(
          "Sent daily banking reminder to " +
            (msg.tokens?.length ?? 0) +
            " tokens; success: " +
            res.successCount +
            ", failure: " +
            res.failureCount,
        );
      }
    } catch (e) {
      logger.error("Error sending FCM messages", e);
    }
  },
);
interface DriverVarianceAlert {
  driverId: string;
  driverName: string;
  expected: number;
  banking: number;
  short: number;
}

/**
 * Variance Alert for Admin
 *
 * Runs every day at 18:00 Africa/Nairobi.
 * For each driver:
 *  - marginToday = sum of today's trip margins
 *  - expensesToday = sum of today's expenses
 *  - bankingToday = sum of today's banking
 *  => expected = marginToday - expensesToday
 *  => short = expected - bankingToday
 *
 * Collects all drivers where short >= MIN_VARIANCE_ALERT and sends
 * a single summary notification to admin/office users.
 *
 * @return {Promise<void>} A promise resolved when processing is complete.
 */
export const varianceAlertForAdmin = onSchedule(
  {
    schedule: "0 18 * * *",
    timeZone: TIMEZONE,
  },
  async (): Promise<void> => {
    logger.info("Running varianceAlertForAdmin...");

    const {start, end} = getTodayRange();

    // We reuse DriverDaily structure for aggregation
    const driverDaily: Record<string, DriverDaily> = {};

    const driversMap = await getDriversMap();
    const adminTokens = await getAdminTokens();

    if (adminTokens.length === 0) {
      logger.info("No admin tokens found; skipping varianceAlertForAdmin.");
      return;
    }

    // ----------------------------------------------------------------------
    // 1) Aggregate today's trips, expenses, banking per driver
    // ----------------------------------------------------------------------
    try {
      // Trips
      const tripsSnap = await db.collection("trips").get();
      tripsSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const date = data.date;
        const driverId = data.driverId as string | undefined;

        if (!driverId) {
          return;
        }
        if (!isInRange(date, start, end)) {
          return;
        }

        const costRaw = data.costPrice;
        const salesRaw = data.salesPrice;
        const marginRaw = data.margin;

        const cost =
          typeof costRaw === "number" ?
            costRaw :
            parseFloat(String(costRaw ?? 0));
        const sales =
          typeof salesRaw === "number" ?
            salesRaw :
            parseFloat(String(salesRaw ?? 0));

        const margin =
          typeof marginRaw === "number" ? marginRaw : sales - cost;

        const agg = getOrCreateDriverDaily(driverDaily, driverId);
        agg.marginToday += margin;
      });

      // Expenses
      const expensesSnap = await db.collection("expenses").get();
      expensesSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const date = data.date;
        const driverId = data.driverId as string | undefined;

        if (!driverId) {
          return;
        }
        if (!isInRange(date, start, end)) {
          return;
        }

        const amountRaw = data.amount;
        const amount =
          typeof amountRaw === "number" ?
            amountRaw :
            parseFloat(String(amountRaw ?? 0));

        const agg = getOrCreateDriverDaily(driverDaily, driverId);
        agg.expensesToday += amount;
      });

      // Banking
      const bankingSnap = await db.collection("banking").get();
      bankingSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const date = data.date;
        const driverId = data.driverId as string | undefined;

        if (!driverId) {
          return;
        }
        if (!isInRange(date, start, end)) {
          return;
        }

        const amountRaw = data.amount;
        const amount =
          typeof amountRaw === "number" ?
            amountRaw :
            parseFloat(String(amountRaw ?? 0));

        const agg = getOrCreateDriverDaily(driverDaily, driverId);
        agg.bankingToday += amount;
      });
    } catch (e) {
      logger.error("Error aggregating data in varianceAlertForAdmin", e);
      return;
    }

    // ----------------------------------------------------------------------
    // 2) Build list of drivers with significant variance
    // ----------------------------------------------------------------------
    const alerts: DriverVarianceAlert[] = [];

    for (const driverId of Object.keys(driverDaily)) {
      const agg = driverDaily[driverId];
      const expected = agg.marginToday - agg.expensesToday;
      const banking = agg.bankingToday;

      if (expected <= 0) {
        continue;
      }

      const short = expected - banking;
      if (short < MIN_VARIANCE_ALERT) {
        continue;
      }

      const driverName = driversMap[driverId] ?? driverId;
      alerts.push({
        driverId,
        driverName,
        expected,
        banking,
        short,
      });
    }

    if (alerts.length === 0) {
      logger.info(
        "No significant variances found for admins. Nothing to notify.",
      );
      return;
    }

    // Sort by largest shortfall first
    alerts.sort((a, b) => b.short - a.short);

    // ----------------------------------------------------------------------
    // 3) Build summary message & send to admins
    // ----------------------------------------------------------------------
    const maxLines = 5;
    const lines: string[] = [];

    alerts.slice(0, maxLines).forEach((alert) => {
      lines.push(
        alert.driverName +
          ": expected " +
          "KES " +
          alert.expected.toFixed(0) +
          ", banked " +
          "KES " +
          alert.banking.toFixed(0) +
          ", short " +
          "KES " +
          alert.short.toFixed(0),
      );
    });

    if (alerts.length > maxLines) {
      const remaining = alerts.length - maxLines;
      lines.push(
        "...and " +
          remaining.toString() +
          " more driver(s) with variance ≥ " +
          MIN_VARIANCE_ALERT.toString() +
          " KES.",
      );
    }

    const body = lines.join("\n");

    const msg: admin.messaging.MulticastMessage = {
      tokens: adminTokens,
      notification: {
        title: "Variance Alert (Today)",
        body,
      },
      data: {
        type: "variance_alert_today",
        count: alerts.length.toString(),
      },
    };

    try {
      const res = await admin.messaging().sendEachForMulticast(msg);
      logger.info(
        "Sent varianceAlertForAdmin to " +
          (msg.tokens?.length ?? 0) +
          " tokens; success: " +
          res.successCount +
          ", failure: " +
          res.failureCount,
      );
    } catch (e) {
      logger.error("Error sending varianceAlertForAdmin", e);
    }
  },
);
/**
 * Missing Trips Alert
 *
 * Runs every day at 19:00 Africa/Nairobi.
 * It:
 *  - Loads all drivers (treats isActive === false as inactive; others active).
 *  - Finds which drivers have ZERO trips today.
 *  - Sends a summary notification to admin/office users with their names.
 *
 * @return {Promise<void>} A promise resolved when processing is complete.
 */
export const missingTripsAlert = onSchedule(
  {
    schedule: "0 19 * * *",
    timeZone: TIMEZONE,
  },
  async (): Promise<void> => {
    logger.info("Running missingTripsAlert...");

    const {start, end} = getTodayRange();

    const driversMap = await getDriversMap();
    const adminTokens = await getAdminTokens();

    if (adminTokens.length === 0) {
      logger.info("No admin tokens found; skipping missingTripsAlert.");
      return;
    }

    // ----------------------------------------------------------------------
    // 1) Determine active drivers
    //    (isActive === false => inactive, everything else => active)
    // ----------------------------------------------------------------------
    const activeDriverIds: string[] = [];

    try {
      const driversSnap = await db.collection("drivers").get();
      driversSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const isActive = data.isActive as boolean | undefined;

        if (isActive === false) {
          return;
        }
        activeDriverIds.push(doc.id);
      });
    } catch (e) {
      logger.error("Error loading drivers in missingTripsAlert", e);
      return;
    }

    if (activeDriverIds.length === 0) {
      logger.info("No active drivers found; skipping missingTripsAlert.");
      return;
    }

    // ----------------------------------------------------------------------
    // 2) Find which drivers have at least one trip today
    // ----------------------------------------------------------------------
    const driversWithTripsToday = new Set<string>();

    try {
      const tripsSnap = await db.collection("trips").get();
      tripsSnap.forEach((doc) => {
        const data = doc.data() as admin.firestore.DocumentData;
        const date = data.date;
        const driverId = data.driverId as string | undefined;

        if (!driverId) {
          return;
        }
        if (!isInRange(date, start, end)) {
          return;
        }

        driversWithTripsToday.add(driverId);
      });
    } catch (e) {
      logger.error(
        "Error loading trips in missingTripsAlert",
        e,
      );
      return;
    }

    // ----------------------------------------------------------------------
    // 3) Compute drivers with NO trips today
    // ----------------------------------------------------------------------
    const missingDriverNames: string[] = [];

    activeDriverIds.forEach((driverId) => {
      if (!driversWithTripsToday.has(driverId)) {
        const name = driversMap[driverId] ?? driverId;
        missingDriverNames.push(name);
      }
    });

    if (missingDriverNames.length === 0) {
      logger.info("All active drivers have at least one trip today.");
      return;
    }

    // ----------------------------------------------------------------------
    // 4) Build message and send to admins
    // ----------------------------------------------------------------------
    const maxNames = 10;
    const shownNames = missingDriverNames.slice(0, maxNames);
    let body =
      "No trips recorded today by: " + shownNames.join(", ");

    if (missingDriverNames.length > maxNames) {
      const remaining = missingDriverNames.length - maxNames;
      body +=
        " ... and " + remaining.toString() + " more driver(s).";
    }

    const msg: admin.messaging.MulticastMessage = {
      tokens: adminTokens,
      notification: {
        title: "Missing Trip Submissions (Today)",
        body,
      },
      data: {
        type: "missing_trips_alert",
        count: missingDriverNames.length.toString(),
      },
    };

    try {
      const res = await admin.messaging().sendEachForMulticast(msg);
      logger.info(
        "Sent missingTripsAlert to " +
          (msg.tokens?.length ?? 0) +
          " tokens; success: " +
          res.successCount +
          ", failure: " +
          res.failureCount,
      );
    } catch (e) {
      logger.error("Error sending missingTripsAlert", e);
    }
  },
);


