import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:mellan_tsms/models/vehicle.dart';


class NewVehicleScreen extends StatefulWidget {
  const NewVehicleScreen({super.key});

  @override
  State<NewVehicleScreen> createState() => _NewVehicleScreenState();
}

class _NewVehicleScreenState extends State<NewVehicleScreen> {
  final _formKey = GlobalKey<FormState>();

  final _regNoController = TextEditingController();
  final _makeModelController = TextEditingController();
  final _yearController = TextEditingController();
  final _capacityController = TextEditingController();

  String? _type;
  bool _isActive = true;

  @override
  void dispose() {
    _regNoController.dispose();
    _makeModelController.dispose();
    _yearController.dispose();
    _capacityController.dispose();
    super.dispose();
  }

  Future<void> _saveVehicle() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }

    final yearText = _yearController.text.trim();
    final int? year =
    yearText.isEmpty ? null : int.tryParse(yearText);

    final vehicle = Vehicle(
      regNo: _regNoController.text.trim().toUpperCase(),
      type: _type!,
      makeModel: _makeModelController.text.trim(),
      year: year,
      capacity: _capacityController.text.trim(),
      isActive: _isActive,
    );

    try {
      await FirebaseFirestore.instance
          .collection('vehicles')
          .add(vehicle.toMap());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vehicle saved to Firestore.')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving vehicle: $e')),
        );
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add New Vehicle / Equipment'),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _regNoController,
                  decoration: const InputDecoration(
                    labelText: 'Registration Number',
                    hintText: 'e.g. KDA 123A',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter registration number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  decoration: const InputDecoration(
                    labelText: 'Type',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Truck',
                      child: Text('Truck'),
                    ),
                    DropdownMenuItem(
                      value: 'Tipper',
                      child: Text('Tipper'),
                    ),
                    DropdownMenuItem(
                      value: 'Trailer',
                      child: Text('Trailer'),
                    ),
                    DropdownMenuItem(
                      value: 'Excavator',
                      child: Text('Excavator'),
                    ),
                    DropdownMenuItem(
                      value: 'Loader',
                      child: Text('Loader'),
                    ),
                    DropdownMenuItem(
                      value: 'Other',
                      child: Text('Other'),
                    ),
                  ],
                  initialValue: _type,
                  onChanged: (value) {
                    setState(() {
                      _type = value;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please select vehicle type';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _makeModelController,
                  decoration: const InputDecoration(
                    labelText: 'Make / Model',
                    hintText: 'e.g. Isuzu FVR, CAT 320D',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter make/model';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _yearController,
                  decoration: const InputDecoration(
                    labelText: 'Year (optional)',
                    hintText: 'e.g. 2016',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return null; // optional
                    }
                    if (int.tryParse(value) == null) {
                      return 'Please enter a valid year';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _capacityController,
                  decoration: const InputDecoration(
                    labelText: 'Capacity / Specs',
                    hintText: 'e.g. 12T, 20m³ tipper',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter capacity/specs';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  subtitle: const Text('If off, vehicle is inactive'),
                  value: _isActive,
                  onChanged: (value) {
                    setState(() {
                      _isActive = value;
                    });
                  },
                ),
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saveVehicle,
                    icon: const Icon(Icons.save),
                    label: const Text('Save Vehicle'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
