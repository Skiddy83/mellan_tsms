import 'package:cloud_firestore/cloud_firestore.dart';

class Driver {
  final String id; // Firestore document id
  final String employeeNo;
  final String fullName;
  final String phone;
  final String idNumber;
  final String licenseNumber;
  final String licenseClass;
  final DateTime licenseExpiry;
  final bool isActive;

  Driver({
    this.id = '',
    required this.employeeNo,
    required this.fullName,
    required this.phone,
    required this.idNumber,
    required this.licenseNumber,
    required this.licenseClass,
    required this.licenseExpiry,
    required this.isActive,
  });

  Map<String, dynamic> toMap() {
    return {
      'employeeNo': employeeNo,
      'fullName': fullName,
      'phone': phone,
      'idNumber': idNumber,
      'licenseNumber': licenseNumber,
      'licenseClass': licenseClass,
      'licenseExpiry': Timestamp.fromDate(licenseExpiry),
      'isActive': isActive,
    };
  }

  factory Driver.fromMap(String id, Map<String, dynamic> map) {
    return Driver(
      id: id,
      employeeNo: map['employeeNo'] ?? '',
      fullName: map['fullName'] ?? '',
      phone: map['phone'] ?? '',
      idNumber: map['idNumber'] ?? '',
      licenseNumber: map['licenseNumber'] ?? '',
      licenseClass: map['licenseClass'] ?? '',
      licenseExpiry: (map['licenseExpiry'] as Timestamp).toDate(),
      isActive: map['isActive'] ?? true,
    );
  }

  factory Driver.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Driver.fromMap(doc.id, data);
  }
}
