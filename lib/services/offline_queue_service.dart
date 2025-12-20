import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class OfflineQueueService {
  OfflineQueueService._internal();
  static final OfflineQueueService instance =
  OfflineQueueService._internal();

  // Keys for local storage
  static const String _tripsKey = 'offline_pending_trips';
  static const String _expensesKey = 'offline_pending_expenses';
  static const String _bankingKey = 'offline_pending_banking';

  // -----------------------
  // Trips
  // NOTE: pending items should include an 'offlineId' field for idempotent sync.
  // -----------------------
  Future<void> addPendingTrip(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_tripsKey) ?? [];
    list.add(jsonEncode(payload));
    await prefs.setStringList(_tripsKey, list);
  }

  Future<List<Map<String, dynamic>>> getPendingTrips() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_tripsKey) ?? [];
    return list
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();
  }

  Future<void> savePendingTrips(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((m) => jsonEncode(m)).toList();
    await prefs.setStringList(_tripsKey, encoded);
  }

  // -----------------------
  // Expenses
  // -----------------------
  Future<void> addPendingExpense(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_expensesKey) ?? [];
    list.add(jsonEncode(payload));
    await prefs.setStringList(_expensesKey, list);
  }

  Future<List<Map<String, dynamic>>> getPendingExpenses() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_expensesKey) ?? [];
    return list
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();
  }

  Future<void> savePendingExpenses(
      List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((m) => jsonEncode(m)).toList();
    await prefs.setStringList(_expensesKey, encoded);
  }

  // -----------------------
  // Banking
  // -----------------------
  Future<void> addPendingBanking(Map<String, dynamic> payload) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_bankingKey) ?? [];
    list.add(jsonEncode(payload));
    await prefs.setStringList(_bankingKey, list);
  }

  Future<List<Map<String, dynamic>>> getPendingBanking() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_bankingKey) ?? [];
    return list
        .map((s) => jsonDecode(s) as Map<String, dynamic>)
        .toList();
  }

  Future<void> savePendingBanking(
      List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = items.map((m) => jsonEncode(m)).toList();
    await prefs.setStringList(_bankingKey, encoded);
  }
}
