import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Stores pending records locally when offline.
///
/// Important: Each item should have a stable `offlineId` so sync can be idempotent.
class OfflineQueueService {
  OfflineQueueService._internal();
  static final OfflineQueueService instance = OfflineQueueService._internal();

  // Keys for local storage
  static const String _tripsKey = 'offline_pending_trips';
  static const String _expensesKey = 'offline_pending_expenses';
  static const String _bankingKey = 'offline_pending_banking';

  // -----------------------
  // Trips
  // -----------------------
  Future<List<Map<String, dynamic>>> getPendingTrips() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_tripsKey) ?? [];
    return list.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
  }

  Future<void> savePendingTrips(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((m) => jsonEncode(m)).toList();
    await prefs.setStringList(_tripsKey, encoded);
  }

  Future<void> addPendingTrip(Map<String, dynamic> item) async {
    final pending = await getPendingTrips();
    pending.add(item);
    await savePendingTrips(pending);
  }

  // -----------------------
  // Expenses
  // -----------------------
  Future<List<Map<String, dynamic>>> getPendingExpenses() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_expensesKey) ?? [];
    return list.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
  }

  Future<void> savePendingExpenses(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((m) => jsonEncode(m)).toList();
    await prefs.setStringList(_expensesKey, encoded);
  }

  Future<void> addPendingExpense(Map<String, dynamic> item) async {
    final pending = await getPendingExpenses();
    pending.add(item);
    await savePendingExpenses(pending);
  }

  // -----------------------
  // Banking
  // -----------------------
  Future<List<Map<String, dynamic>>> getPendingBanking() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_bankingKey) ?? [];
    return list.map((s) => jsonDecode(s) as Map<String, dynamic>).toList();
  }

  Future<void> savePendingBanking(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((m) => jsonEncode(m)).toList();
    await prefs.setStringList(_bankingKey, encoded);
  }

  Future<void> addPendingBanking(Map<String, dynamic> item) async {
    final pending = await getPendingBanking();
    pending.add(item);
    await savePendingBanking(pending);
  }
}
