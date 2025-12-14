import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AssignDriverScreen extends StatefulWidget {
  const AssignDriverScreen({super.key});

  @override
  State<AssignDriverScreen> createState() => _AssignDriverScreenState();
}

class _AssignDriverScreenState extends State<AssignDriverScreen> {
  String? _selectedUserId;
  String? _selectedDriverId;
  String? _selectedVehicleId;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Link Users to Drivers & Vehicles'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text(
              'Step 1: Select a user account (role: driver)\n'
                  'Step 2: Select which Driver record this user belongs to.\n'
                  'Step 3: Select the default Vehicle for this driver.\n'
                  'Step 4: Tap "Save Link".',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),

            // User dropdown (driver users)
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('role', isEqualTo: 'driver')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(
                    'Error loading users: ${snapshot.error}',
                    style: const TextStyle(color: Colors.red),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Text(
                    'No driver users found.\nUse the Register screen to create driver accounts.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red),
                  );
                }

                return DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: 'Driver User (email)',
                    border: OutlineInputBorder(),
                  ),
                  initialValue: _selectedUserId,
                  items: docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final email = data['email'] ?? '';
                    final role = data['role'] ?? '';
                    final driverId = data['driverId'];
                    final vehicleId = data['vehicleId'];
                    final parts = <String>[];
                    if (driverId != null) parts.add('driverId: $driverId');
                    if (vehicleId != null) parts.add('vehicleId: $vehicleId');
                    final subtitle =
                    parts.isEmpty ? '' : ' (${parts.join(', ')})';

                    return DropdownMenuItem<String>(
                      value: doc.id,
                      child: Text('$email [$role]$subtitle'),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedUserId = value;
                    });
                  },
                );
              },
            ),
            const SizedBox(height: 16),

            // Driver dropdown (Driver records)
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('drivers')
                  .orderBy('fullName')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(
                    'Error loading drivers: ${snapshot.error}',
                    style: const TextStyle(color: Colors.red),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Text(
                    'No drivers found.\nAdd drivers first.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red),
                  );
                }

                return DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: 'Driver Record',
                    border: OutlineInputBorder(),
                  ),
                  initialValue: _selectedDriverId,
                  items: docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final name = data['fullName'] ?? '';
                    final employeeNo = data['employeeNo'] ?? '';
                    final display = employeeNo.isNotEmpty
                        ? '$name ($employeeNo)'
                        : name;

                    return DropdownMenuItem<String>(
                      value: doc.id,
                      child: Text(display),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedDriverId = value;
                    });
                  },
                );
              },
            ),
            const SizedBox(height: 16),

            // Vehicle dropdown (default vehicle)
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('vehicles')
                  .orderBy('regNo')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(
                    'Error loading vehicles: ${snapshot.error}',
                    style: const TextStyle(color: Colors.red),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Text(
                    'No vehicles found.\nAdd vehicles first.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.red),
                  );
                }

                return DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: 'Default Vehicle',
                    border: OutlineInputBorder(),
                  ),
                  initialValue: _selectedVehicleId,
                  items: docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final regNo = data['regNo'] ?? '';
                    final type = data['type'] ?? '';
                    final display =
                    type.isNotEmpty ? '$regNo ($type)' : regNo;

                    return DropdownMenuItem<String>(
                      value: doc.id,
                      child: Text(display),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedVehicleId = value;
                    });
                  },
                );
              },
            ),
            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saveLink,
                icon: const Icon(Icons.link),
                label: const Text('Save Link'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveLink() async {
    if (_selectedUserId == null ||
        _selectedDriverId == null ||
        _selectedVehicleId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please select user, driver and vehicle')),
      );
      return;
    }

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_selectedUserId)
          .update({
        'driverId': _selectedDriverId,
        'vehicleId': _selectedVehicleId,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('User linked to driver & vehicle successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving link: $e')),
        );
      }
    }
  }
}
