import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class VehicleManagementScreen extends StatefulWidget {
  const VehicleManagementScreen({super.key});

  @override
  State<VehicleManagementScreen> createState() => _VehicleManagementScreenState();
}

class _VehicleManagementScreenState extends State<VehicleManagementScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _vehicles = [];
  List<Map<String, dynamic>> _drivers = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final vehicleSnap = await FirebaseFirestore.instance
          .collection('vehicles')
          .orderBy('registration')
          .get();

      final driverSnap = await FirebaseFirestore.instance
          .collection('drivers')
          .orderBy('fullName')
          .get();

      setState(() {
        _vehicles = vehicleSnap.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();

        _drivers = driverSnap.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();

        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
      }
      setState(() => _loading = false);
    }
  }

  Future<void> _showVehicleDialog({Map<String, dynamic>? vehicle}) async {
    final isEdit = vehicle != null;
    final regCtrl = TextEditingController(text: vehicle?['registration'] ?? '');
    final makeCtrl = TextEditingController(text: vehicle?['make'] ?? '');
    final modelCtrl = TextEditingController(text: vehicle?['model'] ?? '');
    final yearCtrl = TextEditingController(text: vehicle?['year']?.toString() ?? '');
    final capacityCtrl = TextEditingController(text: vehicle?['capacity']?.toString() ?? '');
    String? selectedDriverId = vehicle?['driverId'];

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isEdit ? 'Edit Vehicle' : 'Add Vehicle'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: regCtrl, decoration: const InputDecoration(labelText: 'Registration'), autofocus: true),
              TextFormField(controller: makeCtrl, decoration: const InputDecoration(labelText: 'Make')),
              TextFormField(controller: modelCtrl, decoration: const InputDecoration(labelText: 'Model')),
              TextFormField(controller: yearCtrl, decoration: const InputDecoration(labelText: 'Year'), keyboardType: TextInputType.number),
              TextFormField(controller: capacityCtrl, decoration: const InputDecoration(labelText: 'Capacity (tons)'), keyboardType: TextInputType.number),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedDriverId,
                decoration: const InputDecoration(labelText: 'Assigned Driver (optional)'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Not assigned')),
                  ..._drivers.map((d) => DropdownMenuItem(value: d['id'], child: Text(d['fullName'] ?? 'Unknown'))),
                ],
                onChanged: (v) => selectedDriverId = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (regCtrl.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registration is required')));
                return;
              }
              final data = {
                'registration': regCtrl.text.trim(),
                'make': makeCtrl.text.trim(),
                'model': modelCtrl.text.trim(),
                'year': int.tryParse(yearCtrl.text),
                'capacity': double.tryParse(capacityCtrl.text),
                'driverId': selectedDriverId,
                'updatedAt': FieldValue.serverTimestamp(),
              };
              try {
                if (isEdit) {
                  await FirebaseFirestore.instance.collection('vehicles').doc(vehicle['id']).update(data);
                } else {
                  await FirebaseFirestore.instance.collection('vehicles').add(data);
                }
                Navigator.pop(context);
                _loadData();
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(isEdit ? 'Vehicle updated' : 'Vehicle added')));
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
              }
            },
            child: Text(isEdit ? 'Update' : 'Add'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteVehicle(String id, String reg) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Vehicle'),
        content: Text('Delete $reg?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await FirebaseFirestore.instance.collection('vehicles').doc(id).delete();
      _loadData();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vehicle deleted')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vehicle Management'), actions: [
        IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData),
      ]),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showVehicleDialog(),
        label: const Text('Add Vehicle'),
        icon: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _vehicles.isEmpty
          ? const Center(child: Text('No vehicles yet'))
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _vehicles.length,
        itemBuilder: (context, index) {
          final v = _vehicles[index];
          final driverName = v['driverId'] != null
              ? _drivers.firstWhere((d) => d['id'] == v['driverId'], orElse: () => {'fullName': 'Unknown'})['fullName']
              : 'Not assigned';
          return Card(
            child: ListTile(
              leading: const Icon(Icons.local_shipping, color: Colors.blue),
              title: Text(v['registration'] ?? 'No reg'),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${v['make'] ?? ''} ${v['model'] ?? ''} ${v['year'] ?? ''}'),
                  Text('Capacity: ${v['capacity'] ?? 'N/A'} tons'),
                  Text('Driver: $driverName'),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showVehicleDialog(vehicle: v)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _deleteVehicle(v['id'], v['registration'] ?? 'this vehicle')),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}