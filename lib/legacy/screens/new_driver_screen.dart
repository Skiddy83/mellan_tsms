import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:mellan_tsms/models/driver.dart';


class NewDriverScreen extends StatefulWidget {
  const NewDriverScreen({super.key});

  @override
  State<NewDriverScreen> createState() => _NewDriverScreenState();
}

class _NewDriverScreenState extends State<NewDriverScreen> {
  final _formKey = GlobalKey<FormState>();

  final _employeeNoController = TextEditingController();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _idNumberController = TextEditingController();
  final _licenseNumberController = TextEditingController();
  final _licenseClassController = TextEditingController();

  DateTime _licenseExpiry = DateTime.now().add(const Duration(days: 365));
  bool _isActive = true;

  @override
  void dispose() {
    _employeeNoController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _idNumberController.dispose();
    _licenseNumberController.dispose();
    _licenseClassController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return '$d-$m-$y';
  }

  Future<void> _pickLicenseExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _licenseExpiry,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 10)),
    );

    if (picked != null) {
      setState(() {
        _licenseExpiry = picked;
      });
    }
  }

  Future<void> _saveDriver() async {
    if (_formKey.currentState?.validate() != true) {
      return;
    }

    final driver = Driver(
      employeeNo: _employeeNoController.text.trim(),
      fullName: _fullNameController.text.trim(),
      phone: _phoneController.text.trim(),
      idNumber: _idNumberController.text.trim(),
      licenseNumber: _licenseNumberController.text.trim(),
      licenseClass: _licenseClassController.text.trim(),
      licenseExpiry: _licenseExpiry,
      isActive: _isActive,
    );

    try {
      await FirebaseFirestore.instance
          .collection('drivers')
          .add(driver.toMap());

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Driver saved to Firestore.')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving driver: $e')),
        );
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add New Driver'),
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
                  controller: _employeeNoController,
                  decoration: const InputDecoration(
                    labelText: 'Employee / Driver ID',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter employee/driver ID';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter full name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _phoneController,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number',
                    hintText: 'e.g. 0722xxxxxx',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.phone,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter phone number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _idNumberController,
                  decoration: const InputDecoration(
                    labelText: 'National ID Number',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter ID number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _licenseNumberController,
                  decoration: const InputDecoration(
                    labelText: 'Driver\'s License Number',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter license number';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _licenseClassController,
                  decoration: const InputDecoration(
                    labelText: 'License Class',
                    hintText: 'e.g. BCE, FG, etc.',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter license class';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'License Expiry: ${_formatDate(_licenseExpiry)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _pickLicenseExpiryDate,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: const Text('Change'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Active'),
                  subtitle: const Text('If off, driver is inactive'),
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
                    onPressed: _saveDriver,
                    icon: const Icon(Icons.save),
                    label: const Text('Save Driver'),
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
