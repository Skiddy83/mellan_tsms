import 'package:cloud_firestore/cloud_firestore.dart';

import 'offline_queue_service.dart';

class SyncService {
  SyncService._internal();
  static final SyncService instance = SyncService._internal();

  Future<void> syncAllPending() async {
    await _syncTrips();
    await _syncExpenses();
    await _syncBanking();
  }

  // -----------------------
  // Trips
  // -----------------------
  Future<void> _syncTrips() async {
    final pending = await OfflineQueueService.instance.getPendingTrips();
    if (pending.isEmpty) return;

    final remaining = <Map<String, dynamic>>[];

    for (final offline in pending) {
      try {
        final payload = _tripOfflineToFirestore(offline);

        final offlineId = (payload['offlineId'] as String?) ??
            FirebaseFirestore.instance.collection('trips').doc().id;

        payload['offlineId'] = offlineId;
        payload['source'] = 'offline_sync';
        payload['createdAt'] ??= FieldValue.serverTimestamp();

        await FirebaseFirestore.instance
            .collection('trips')
            .doc(offlineId)
            .set(payload, SetOptions(merge: false));
      } catch (e) {
        remaining.add(offline);
      }
    }

    await OfflineQueueService.instance.savePendingTrips(remaining);
  }

  Map<String, dynamic> _tripOfflineToFirestore(Map<String, dynamic> offline) {
    final payload = Map<String, dynamic>.from(offline);

    // Ensure companyId exists
    payload['companyId'] ??= 'default';

    // Convert dateString → Timestamp if present
    final dateStr = payload['dateString'] as String?;
    if (dateStr != null && dateStr.isNotEmpty) {
      try {
        payload['date'] = Timestamp.fromDate(DateTime.parse(dateStr));
      } catch (_) {}
    }

    // Remove offline-only helper fields if needed (keep dateString for reporting if you use it)
    return payload;
  }

  // -----------------------
  // Expenses
  // -----------------------
  Future<void> _syncExpenses() async {
    final pending = await OfflineQueueService.instance.getPendingExpenses();
    if (pending.isEmpty) return;

    final remaining = <Map<String, dynamic>>[];

    for (final offline in pending) {
      try {
        final payload = _expenseOfflineToFirestore(offline);

        final offlineId = (payload['offlineId'] as String?) ??
            FirebaseFirestore.instance.collection('expenses').doc().id;

        payload['offlineId'] = offlineId;
        payload['companyId'] ??= 'default';
        payload['source'] = 'offline_sync';
        payload['createdAt'] = FieldValue.serverTimestamp();

        await FirebaseFirestore.instance
            .collection('expenses')
            .doc(offlineId)
            .set(payload, SetOptions(merge: false));
      } catch (e) {
        remaining.add(offline);
      }
    }

    await OfflineQueueService.instance.savePendingExpenses(remaining);
  }

  Map<String, dynamic> _expenseOfflineToFirestore(Map<String, dynamic> offline) {
    final payload = Map<String, dynamic>.from(offline);

    // Convert dateString → Timestamp
    final dateStr = payload.remove('dateString') as String?;
    final dt = dateStr != null ? DateTime.tryParse(dateStr) : null;
    payload['date'] = Timestamp.fromDate(dt ?? DateTime.now());

    // Ensure companyId exists
    payload['companyId'] ??= 'default';

    return payload;
  }

  // -----------------------
  // Banking
  // -----------------------
  Future<void> _syncBanking() async {
    final pending = await OfflineQueueService.instance.getPendingBanking();
    if (pending.isEmpty) return;

    final remaining = <Map<String, dynamic>>[];

    for (final offline in pending) {
      try {
        final payload = _bankingOfflineToFirestore(offline);

        final offlineId = (payload['offlineId'] as String?) ??
            FirebaseFirestore.instance.collection('banking').doc().id;

        payload['offlineId'] = offlineId;
        payload['companyId'] ??= 'default';
        payload['source'] = 'offline_sync';
        payload['createdAt'] = FieldValue.serverTimestamp();

        await FirebaseFirestore.instance
            .collection('banking')
            .doc(offlineId)
            .set(payload, SetOptions(merge: false));
      } catch (e) {
        remaining.add(offline);
      }
    }

    await OfflineQueueService.instance.savePendingBanking(remaining);
  }

  Map<String, dynamic> _bankingOfflineToFirestore(Map<String, dynamic> offline) {
    final payload = Map<String, dynamic>.from(offline);

    final dateStr = payload.remove('dateString') as String?;
    final dt = dateStr != null ? DateTime.tryParse(dateStr) : null;
    payload['date'] = Timestamp.fromDate(dt ?? DateTime.now());

    payload['companyId'] ??= 'default';

    return payload;
  }
}
