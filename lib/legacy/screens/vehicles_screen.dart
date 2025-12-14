import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:mellan_tsms/models/vehicle.dart';
import 'package:mellan_tsms/legacy/screens/new_vehicle_screen.dart';

class VehiclesScreen extends StatefulWidget {
  const VehiclesScreen({super.key});

  @override
  State<VehiclesScreen> createState() => _VehiclesScreenState();
}

class _VehiclesScreenState extends State<VehiclesScreen> {
  Future<void> _openNewVehicleForm() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const NewVehicleScreen(),
      ),
    );
    // StreamBuilder will refresh
  }

  @override
  Widget build(BuildContext context) {
    final vehiclesQuery = FirebaseFirestore.instance
        .collection('vehicles')
        .orderBy('regNo');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vehicles & Equipment'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: vehiclesQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Error loading vehicles'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(
              child: Text(
                'No vehicles/equipment added yet.\nTap the + button to add one.',
                textAlign: TextAlign.center,
              ),
            );
          }

          final vehicles =
          docs.map((doc) => Vehicle.fromFirestore(doc)).toList();

          return ListView.builder(
            itemCount: vehicles.length,
            itemBuilder: (context, index) {
              final v = vehicles[index];
              return Card(
                margin:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  leading: const Icon(Icons.local_shipping),
                  title: Text(
                    '${v.regNo} (${v.type})',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Make/Model: ${v.makeModel}\n'
                        'Year: ${v.year?.toString() ?? 'N/A'} • Capacity: ${v.capacity}\n'
                        'Status: ${v.isActive ? 'Active' : 'Inactive'}',
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openNewVehicleForm,
        icon: const Icon(Icons.add),
        label: const Text('Add Vehicle'),
      ),
    );
  }
}
