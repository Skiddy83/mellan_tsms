import 'package:cloud_firestore/cloud_firestore.dart';

class Trip {
  final String id; // Firestore document id

  // Link to driver
  final String? driverId;
  final String? driverName;

  // Link to vehicle
  final String? vehicleId;
  final String? vehicleRegNo;

  final int tripNumber;
  final DateTime date;
  final String saleType;
  final String typeOfGoods;
  final String itemDescription;
  final String invoiceNumber;
  final String deliveryNumber;
  final String deliveryLocation;
  final double costPrice;
  final double salesPrice;
  final double balance;

  Trip({
    this.id = '',
    this.driverId,
    this.driverName,
    this.vehicleId,
    this.vehicleRegNo,
    required this.tripNumber,
    required this.date,
    required this.saleType,
    required this.typeOfGoods,
    required this.itemDescription,
    required this.invoiceNumber,
    required this.deliveryNumber,
    required this.deliveryLocation,
    required this.costPrice,
    required this.salesPrice,
    required this.balance,
  });

  Map<String, dynamic> toMap() {
    return {
      'driverId': driverId,
      'driverName': driverName,
      'vehicleId': vehicleId,
      'vehicleRegNo': vehicleRegNo,
      'tripNumber': tripNumber,
      'date': Timestamp.fromDate(date),
      'saleType': saleType,
      'typeOfGoods': typeOfGoods,
      'itemDescription': itemDescription,
      'invoiceNumber': invoiceNumber,
      'deliveryNumber': deliveryNumber,
      'deliveryLocation': deliveryLocation,
      'costPrice': costPrice,
      'salesPrice': salesPrice,
      'balance': balance,
    };
  }

  factory Trip.fromMap(String id, Map<String, dynamic> map) {
    return Trip(
      id: id,
      driverId: map['driverId'],
      driverName: map['driverName'],
      vehicleId: map['vehicleId'],
      vehicleRegNo: map['vehicleRegNo'],
      tripNumber: map['tripNumber'] ?? 0,
      date: (map['date'] as Timestamp).toDate(),
      saleType: map['saleType'] ?? '',
      typeOfGoods: map['typeOfGoods'] ?? '',
      itemDescription: map['itemDescription'] ?? '',
      invoiceNumber: map['invoiceNumber'] ?? '',
      deliveryNumber: map['deliveryNumber'] ?? '',
      deliveryLocation: map['deliveryLocation'] ?? '',
      costPrice: (map['costPrice'] ?? 0).toDouble(),
      salesPrice: (map['salesPrice'] ?? 0).toDouble(),
      balance: (map['balance'] ?? 0).toDouble(),
    );
  }

  factory Trip.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Trip.fromMap(doc.id, data);
  }
}
