import 'package:cloud_firestore/cloud_firestore.dart';

class BankingEntry {
  final String id; // Firestore document id
  final DateTime date;
  final String? driverName; // optional for now
  final String? vehicleReg; // optional for now
  final String bankAccount;
  final double amount;
  final String paymentMethod; // Cash / M-Pesa / Bank transfer
  final String reference; // Bank slip, MPESA code, etc.
  final String notes;

  BankingEntry({
    this.id = '',
    required this.date,
    required this.driverName,
    required this.vehicleReg,
    required this.bankAccount,
    required this.amount,
    required this.paymentMethod,
    required this.reference,
    required this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(date),
      'driverName': driverName,
      'vehicleReg': vehicleReg,
      'bankAccount': bankAccount,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'reference': reference,
      'notes': notes,
    };
  }

  factory BankingEntry.fromMap(String id, Map<String, dynamic> map) {
    return BankingEntry(
      id: id,
      date: (map['date'] as Timestamp).toDate(),
      driverName: map['driverName'],
      vehicleReg: map['vehicleReg'],
      bankAccount: map['bankAccount'] ?? '',
      amount: (map['amount'] ?? 0).toDouble(),
      paymentMethod: map['paymentMethod'] ?? '',
      reference: map['reference'] ?? '',
      notes: map['notes'] ?? '',
    );
  }

  factory BankingEntry.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return BankingEntry.fromMap(doc.id, data);
  }
}
