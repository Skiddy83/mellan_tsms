import 'package:cloud_firestore/cloud_firestore.dart';

import 'offline_queue_service.dart';

class SyncService {
  SyncService._internal();
  static final SyncService instance = SyncService._internal();

  // Call this when network comes back
  Future<void> syncAllPending() async {
    await _syncTrips();
    await _syncExpenses();
    await _syncBanking();
  }

  // -----------------------
  // Trips
  // -----------------------
  Future<void> _syncTrips() async {
    final pending =
    await OfflineQueueService.instance.getPendingTrips();
    if (pending.isEmpty) return;

    final remaining = <Map<String, dynamic>>[];

    for (final offline in pending) {
      try {
        final payload = _tripOfflineToFirestore(offline);
        await FirebaseFirestore.instance
            .collection('trips')
            .add(payload);
      } catch (e) {
        // Keep this one; maybe next time it works
        remaining.add(offline);
      }
    }

    await OfflineQueueService.instance.savePendingTrips(remaining);
  }

  Map<String, dynamic> _tripOfflineToFirestore(
      Map<String, dynamic> offline) {
    final dateStr = offline['dateString'] as String?;
    DateTime dt;
    if (dateStr != null) {
      dt = DateTime.parse(dateStr);
    } else {
      dt = DateTime.now();
    }

    // Build a new map to avoid leaking dateString into Firestore
    final data = Map<String, dynamic>.from(offline);
    data.remove('dateString');

    data['date'] = Timestamp.fromDate(dt);
    data['createdAt'] = FieldValue.serverTimestamp();

    return data;
  }

  // -----------------------
  // Expenses
  // -----------------------
  Future<void> _syncExpenses() async {
    final pending =
    await OfflineQueueService.instance.getPendingExpenses();
    if (pending.isEmpty) return;

    // Ensure every offline item has a stable offlineId (idempotent sync)
    for (var i = 0; i < pending.length; i++) {
      final item = pending[i];
      final id = item['offlineId'];
      if (id == null || (id is String && id.isEmpty)) {
        item['offlineId'] =
            FirebaseFirestore.instance.collection('expenses').doc().id;
      }
    }
    await OfflineQueueService.instance.savePendingExpenses(pending);

    final remaining = <Map<String, dynamic>>[];

    for (final offline in pending) {
      try {
        final payload = _expenseOfflineToFirestore(offline);
        final offlineId = (payload['offlineId'] as String?) ??
            (offline['offlineId'] as String);
        await FirebaseFirestore.instance
            .collection('expenses')
            .doc(offlineId)
            .set(payload);
      } catch (e) {
        remaining.add(offline);
      }
    }

    await OfflineQueueService.instance.savePendingExpenses(remaining);
  }

  Map<String, dynamic> _expenseOfflineToFirestore(
      Map<String, dynamic> offline) {
    final dateStr = offline['dateString'] as String?;
    DateTime dt;
    if (dateStr != null) {
      dt = DateTime.parse(dateStr);
    } else {
      dt = DateTime.now();
    }

    final data = Map<String, dynamic>.from(offline);
    data.remove('dateString');
    data['date'] = Timestamp.fromDate(dt);
    data['createdAt'] = FieldValue.serverTimestamp();
    return data;
  }

  // -----------------------
  // Banking
  // -----------------------
  Future<void> _syncBanking() async {
    final pending =
    await OfflineQueueService.instance.getPendingBanking();
    if (pending.isEmpty) return;

    // Ensure every offline item has a stable offlineId (idempotent sync)
    for (var i = 0; i < pending.length; i++) {
      final item = pending[i];
      final id = item['offlineId'];
      if (id == null || (id is String && id.isEmpty)) {
        item['offlineId'] =
            FirebaseFirestore.instance.collection('banking').doc().id;
      }
    }
    await OfflineQueueService.instance.savePendingBanking(pending);

    final remaining = <Map<String, dynamic>>[];

    for (final offline in pending) {
      try {
        final payload = _bankingOfflineToFirestore(offline);
        final offlineId = (payload['offlineId'] as String?) ??
            (offline['offlineId'] as String);
        await FirebaseFirestore.instance
            .collection('banking')
            .doc(offlineId)
            .set(payload);
      } catch (e) {
        remaining.add(offline);
      }
    }

    await OfflineQueueService.instance.savePendingBanking(remaining);
  }

  Map<String, dynamic> _bankingOfflineToFirestore(
      Map<String, dynamic> offline) {
    final dateStr = offline['dateString'] as String?;
    DateTime dt;
    if (dateStr != null) {
      dt = DateTime.parse(dateStr);
    } else {
      dt = DateTime.now();
    }

    final data = Map<String, dynamic>.from(offline);
    data.remove('dateString');
    data['date'] = Timestamp.fromDate(dt);
    data['createdAt'] = FieldValue.serverTimestamp();
    return data;
  }
}
