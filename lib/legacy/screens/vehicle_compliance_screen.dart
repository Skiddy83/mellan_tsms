import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class VehicleComplianceScreen extends StatefulWidget {
  const VehicleComplianceScreen({super.key});

  @override
  State<VehicleComplianceScreen> createState() => _VehicleComplianceScreenState();
}

class _VehicleComplianceScreenState extends State<VehicleComplianceScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _vehicles = [];

  @override
  void initState() {
    super.initState();
    _loadVehicles();
  }

  Future<void> _loadVehicles() async {
    setState(() => _loading = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('vehicles')
          .orderBy('registration')
          .get();

      setState(() {
        _vehicles = snap.docs.map((doc) {
          final data = doc.data();
          data['id'] = doc.id;
          return data;
        }).toList();
        _loading = false;
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      setState(() => _loading = false);
    }
  }

  Color _getStatusColor(DateTime? expiry) {
    if (expiry == null) return Colors.grey;
    final daysLeft = expiry.difference(DateTime.now()).inDays;
    if (daysLeft < 0) return Colors.red;
    if (daysLeft <= 30) return Colors.orange;
    return Colors.green;
  }

  String _getStatusText(DateTime? expiry) {
    if (expiry == null) return 'No expiry';
    final daysLeft = expiry.difference(DateTime.now()).inDays;
    if (daysLeft < 0) return 'Expired';
    if (daysLeft == 0) return 'Expires today';
    if (daysLeft <= 30) return 'Expires in $daysLeft days';
    return 'Valid';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vehicle Compliance & Alerts')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _vehicles.isEmpty
          ? const Center(child: Text('No vehicles found'))
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _vehicles.length,
        itemBuilder: (context, index) {
          final v = _vehicles[index];
          final insuranceExpiry = v['insuranceExpiry'] != null
              ? (v['insuranceExpiry'] as Timestamp).toDate()
              : null;
          final roadWorthyExpiry = v['roadWorthyExpiry'] != null
              ? (v['roadWorthyExpiry'] as Timestamp).toDate()
              : null;

          return Card(
            child: ExpansionTile(
              leading: CircleAvatar(
                backgroundColor: _getStatusColor(insuranceExpiry),
                child: const Icon(Icons.local_shipping, color: Colors.white),
              ),
              title: Text(v['registration'] ?? 'No registration'),
              subtitle: Text('${v['make'] ?? ''} ${v['model'] ?? ''}'),
              children: [
                ListTile(
                  title: const Text('Insurance Expiry'),
                  subtitle: Text(_getStatusText(insuranceExpiry)),
                  trailing: Icon(Icons.circle, color: _getStatusColor(insuranceExpiry)),
                ),
                ListTile(
                  title: const Text('Roadworthy Expiry'),
                  subtitle: Text(_getStatusText(roadWorthyExpiry)),
                  trailing: Icon(Icons.circle, color: _getStatusColor(roadWorthyExpiry)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}