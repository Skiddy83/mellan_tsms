import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models/driver.dart';
import 'package:mellan_tsms/legacy/screens/new_driver_screen.dart';

class DriversScreen extends StatefulWidget {
  const DriversScreen({super.key});

  @override
  State<DriversScreen> createState() => _DriversScreenState();
}

class _DriversScreenState extends State<DriversScreen> {
  Future<void> _openNewDriverForm() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const NewDriverScreen(),
      ),
    );
    // StreamBuilder will refresh automatically
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return '$d-$m-$y';
  }

  @override
  Widget build(BuildContext context) {
    final driversQuery = FirebaseFirestore.instance
        .collection('drivers')
        .orderBy('fullName');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Drivers'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: driversQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Error loading drivers'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                'No drivers added yet.\nTap the + button to add a driver.',
                textAlign: TextAlign.center,
              ),
            );
          }

          final drivers =
          docs.map((doc) => Driver.fromFirestore(doc)).toList();

          return ListView.builder(
            itemCount: drivers.length,
            itemBuilder: (context, index) {
              final d = drivers[index];

              final expiry = _formatDate(d.licenseExpiry);
              final now = DateTime.now();
              final daysToExpiry =
                  d.licenseExpiry.difference(DateTime(now.year, now.month, now.day)).inDays;

              String expiryInfo = 'License Expiry: $expiry';
              Color expiryColor = Colors.black;

              if (daysToExpiry < 0) {
                expiryInfo += ' (EXPIRED)';
                expiryColor = Colors.red;
              } else if (daysToExpiry <= 30) {
                expiryInfo += ' (Expiring soon)';
                expiryColor = Colors.orange;
              }

              return Card(
                margin:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      d.fullName.isNotEmpty ? d.fullName[0] : '?',
                    ),
                  ),
                  title: Text(
                    '${d.fullName} (${d.employeeNo})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Phone: ${d.phone} • ID: ${d.idNumber}'),
                      Text('License: ${d.licenseNumber} (${d.licenseClass})'),
                      Text(
                        expiryInfo,
                        style: TextStyle(color: expiryColor),
                      ),
                      Text(
                        d.isActive ? 'Status: Active' : 'Status: Inactive',
                      ),
                    ],
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewDriverForm,
        icon: const Icon(Icons.add),
        label: const Text('Add Driver'),
      ),
    );
  }
}
