import 'package:cloud_firestore/cloud_firestore.dart';

class Vehicle {
  final String id; // Firestore document id
  final String regNo;
  final String type; // Truck, Tipper, Excavator, etc.
  final String makeModel;
  final int? year;
  final String capacity;
  final bool isActive;

  Vehicle({
    this.id = '',
    required this.regNo,
    required this.type,
    required this.makeModel,
    required this.year,
    required this.capacity,
    required this.isActive,
  });

  Map<String, dynamic> toMap() {
    return {
      'regNo': regNo,
      'type': type,
      'makeModel': makeModel,
      'year': year,
      'capacity': capacity,
      'isActive': isActive,
    };
  }

  factory Vehicle.fromMap(String id, Map<String, dynamic> map) {
    return Vehicle(
      id: id,
      regNo: map['regNo'] ?? '',
      type: map['type'] ?? '',
      makeModel: map['makeModel'] ?? '',
      year: map['year'],
      capacity: map['capacity'] ?? '',
      isActive: map['isActive'] ?? true,
    );
  }

  factory Vehicle.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Vehicle.fromMap(doc.id, data);
  }
}
