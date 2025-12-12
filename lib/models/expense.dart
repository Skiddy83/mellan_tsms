import 'package:cloud_firestore/cloud_firestore.dart';

class Expense {
  final String id; // Firestore document id
  final DateTime date;
  final String expenseType;
  final String? vehicleReg; // optional
  final String description;
  final double amount;
  final String paymentMethod;
  final String reference;
  final String notes;

  Expense({
    this.id = '',
    required this.date,
    required this.expenseType,
    required this.vehicleReg,
    required this.description,
    required this.amount,
    required this.paymentMethod,
    required this.reference,
    required this.notes,
  });

  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(date),
      'expenseType': expenseType,
      'vehicleReg': vehicleReg,
      'description': description,
      'amount': amount,
      'paymentMethod': paymentMethod,
      'reference': reference,
      'notes': notes,
    };
  }

  factory Expense.fromMap(String id, Map<String, dynamic> map) {
    return Expense(
      id: id,
      date: (map['date'] as Timestamp).toDate(),
      expenseType: map['expenseType'] ?? '',
      vehicleReg: map['vehicleReg'],
      description: map['description'] ?? '',
      amount: (map['amount'] ?? 0).toDouble(),
      paymentMethod: map['paymentMethod'] ?? '',
      reference: map['reference'] ?? '',
      notes: map['notes'] ?? '',
    );
  }

  factory Expense.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Expense.fromMap(doc.id, data);
  }
}
