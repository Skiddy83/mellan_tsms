import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:mellan_tsms/services/offline_queue_service.dart';

class NewBankingScreen extends StatefulWidget {
  const NewBankingScreen({super.key});

  @override
  State<NewBankingScreen> createState() => _NewBankingScreenState();
}

class _NewBankingScreenState extends State<NewBankingScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _loadingContext = true;
  bool _saving = false;

  String? _currentRole; // driver / admin / office
  String? _driverId;
  String? _driverName;
  String? _linkedVehicleId;

  DateTime _date = DateTime.now();

  // Dropdowns
  String _bankAccount = 'mellan_kes';
  String _paymentMethod = 'cash';

  // Controllers
  final TextEditingController _driverNameController = TextEditingController();
  final TextEditingController _vehicleRegController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _referenceController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  @override
  void dispose() {
    _driverNameController.dispose();
    _vehicleRegController.dispose();
    _amountController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadUserContext() async {
    setState(() {
      _loadingContext = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() {
          _loadingContext = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No logged-in user. Please log in again.'),
          ),
        );
        return;
      }

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      String? role = 'driver';
      String? driverId;
      String? driverName = user.email;
      String? linkedVehicleId;

      if (userDoc.exists) {
        final u = userDoc.data() as Map<String, dynamic>;
        role = u['role'] as String? ?? role;
        driverId = u['driverId'] as String?;
        linkedVehicleId = u['linkedVehicleId'] as String?;
      }

      String? driverFullName;
      if (driverId != null) {
        final dDoc = await FirebaseFirestore.instance
            .collection('drivers')
            .doc(driverId)
            .get();
        if (dDoc.exists) {
          final d = dDoc.data() as Map<String, dynamic>;
          driverFullName =
              (d['fullName'] as String?) ?? (d['name'] as String?) ?? driverName;
        }
      }

      String? vehicleReg;
      if (linkedVehicleId != null) {
        final vDoc = await FirebaseFirestore.instance
            .collection('vehicles')
            .doc(linkedVehicleId)
            .get();
        if (vDoc.exists) {
          final v = vDoc.data() as Map<String, dynamic>;
          vehicleReg =
              (v['registration'] as String?) ?? (v['regNumber'] as String?) ?? '';
        }
      }

      setState(() {
        _currentRole = role;
        _driverId = driverId;
        _driverName = driverFullName ?? driverName;
        _linkedVehicleId = linkedVehicleId;
        _driverNameController.text = _driverName ?? '';
        _vehicleRegController.text = vehicleReg ?? '';
        _loadingContext = false;
      });
    } catch (e) {
      setState(() {
        _loadingContext = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading context: $e')),
      );
    }
  }

  String _formatDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _date = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _saveBanking() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    if (_driverId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No driver linked to this user.')),
      );
      return;
    }

    setState(() {
      _saving = true;
    });

    try {
      final connectivityResult =
      await Connectivity().checkConnectivity();
      final isOnline = connectivityResult != ConnectivityResult.none;

      final driverId = _driverId!;
      final driverName = _driverName ?? '';
      final vehicleId = _linkedVehicleId;
      final vehicleReg = _vehicleRegController.text.trim();

      final amountText = _amountController.text.trim();
      final amount = double.tryParse(amountText) ?? 0.0;

      // OFFLINE-FRIENDLY payload
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final offlineId = FirebaseFirestore.instance.collection('banking').doc().id;

      final offlinePayload = <String, dynamic>{
        'offlineId': offlineId,
        'companyId': 'default',
        'createdByUid': uid,
        'source': isOnline ? 'online' : 'offline_pending',
        'driverId': driverId,
        'driverName': driverName,
        'vehicleId': vehicleId,
        'vehicleReg': vehicleReg,
        'dateString': _date.toIso8601String(),
        'bankAccount': _bankAccount,
        'amount': amount,
        'paymentMethod': _paymentMethod,
        'reference': _referenceController.text.trim(),
        'notes': _notesController.text.trim(),
      };

      if (isOnline) {
        final firestorePayload =
        Map<String, dynamic>.from(offlinePayload);
        final dateStr =
        firestorePayload.remove('dateString') as String?;
        final dt = dateStr != null
            ? DateTime.parse(dateStr)
            : DateTime.now();
        firestorePayload['date'] = Timestamp.fromDate(dt);
        firestorePayload['createdAt'] = FieldValue.serverTimestamp();

        await FirebaseFirestore.instance
            .collection('banking')
            .doc(offlineId)
            .set(firestorePayload, SetOptions(merge: false));

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Banking saved online.')),
          );
          Navigator.of(context).pop();
        }
      } else {
        await OfflineQueueService.instance
            .addPendingBanking(offlinePayload);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Offline: Banking saved locally and will sync when online.',
              ),
            ),
          );
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      // Fallback: try to save offline
      try {
        await OfflineQueueService.instance.addPendingBanking({
          'driverId': _driverId,
          'driverName': _driverName,
          'vehicleId': _linkedVehicleId,
          'vehicleReg': _vehicleRegController.text.trim(),
          'dateString': _date.toIso8601String(),
          'bankAccount': _bankAccount,
          'amount':
          double.tryParse(_amountController.text.trim()) ?? 0.0,
          'paymentMethod': _paymentMethod,
          'reference': _referenceController.text.trim(),
          'notes': _notesController.text.trim(),
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error saving online, but banking saved offline for sync: $e',
              ),
            ),
          );
          Navigator.of(context).pop();
        }
      } catch (e2) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error saving banking (online & offline paths): $e2',
              ),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Record Bank Deposit'),
      ),
      body: _loadingContext
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              _buildDateRow(),
              const SizedBox(height: 12),
              _buildDriverVehicleSection(),
              const SizedBox(height: 12),
              _buildBankAccountField(),
              const SizedBox(height: 12),
              _buildAmountField(),
              const SizedBox(height: 12),
              _buildPaymentMethodField(),
              const SizedBox(height: 12),
              _buildReferenceField(),
              const SizedBox(height: 12),
              _buildNotesField(),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _saving ? null : _saveBanking,
                icon: _saving
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor:
                    AlwaysStoppedAnimation(Colors.white),
                  ),
                )
                    : const Icon(Icons.save),
                label: Text(_saving ? 'Saving...' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDateRow() {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: _pickDate,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Date',
                border: OutlineInputBorder(),
              ),
              child: Text(_formatDate(_date)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDriverVehicleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: _driverNameController,
          decoration: const InputDecoration(
            labelText: 'Driver Name',
            border: OutlineInputBorder(),
          ),
          readOnly: _currentRole == 'driver',
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Driver name is required';
            }
            return null;
          },
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _vehicleRegController,
          decoration: const InputDecoration(
            labelText: 'Vehicle Registration',
            border: OutlineInputBorder(),
          ),
          readOnly: _currentRole == 'driver' && _linkedVehicleId != null,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Vehicle is required';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildBankAccountField() {
    return DropdownButtonFormField<String>(
      initialValue: _bankAccount,
      decoration: const InputDecoration(
        labelText: 'Bank Account',
        border: OutlineInputBorder(),
      ),
      items: const [
        DropdownMenuItem(
          value: 'mellan_kes',
          child: Text('Mellan KES Main'),
        ),
        DropdownMenuItem(
          value: 'mellan_usd',
          child: Text('Mellan USD Account'),
        ),
        DropdownMenuItem(
          value: 'other',
          child: Text('Other'),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _bankAccount = value;
        });
      },
    );
  }

  Widget _buildAmountField() {
    return TextFormField(
      controller: _amountController,
      decoration: const InputDecoration(
        labelText: 'Amount (KES)',
        border: OutlineInputBorder(),
      ),
      keyboardType:
      const TextInputType.numberWithOptions(decimal: true),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Amount is required';
        }
        final parsed = double.tryParse(value.trim());
        if (parsed == null || parsed <= 0) {
          return 'Enter a valid amount';
        }
        return null;
      },
    );
  }

  Widget _buildPaymentMethodField() {
    return DropdownButtonFormField<String>(
      initialValue: _paymentMethod,
      decoration: const InputDecoration(
        labelText: 'Payment Method',
        border: OutlineInputBorder(),
      ),
      items: const [
        DropdownMenuItem(
          value: 'cash',
          child: Text('Cash'),
        ),
        DropdownMenuItem(
          value: 'mpesa',
          child: Text('M-Pesa'),
        ),
        DropdownMenuItem(
          value: 'cheque',
          child: Text('Cheque'),
        ),
        DropdownMenuItem(
          value: 'rtgs',
          child: Text('Bank Transfer / RTGS'),
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() {
          _paymentMethod = value;
        });
      },
    );
  }

  Widget _buildReferenceField() {
    return TextFormField(
      controller: _referenceController,
      decoration: const InputDecoration(
        labelText: 'Bank Slip / Reference',
        border: OutlineInputBorder(),
      ),
    );
  }

  Widget _buildNotesField() {
    return TextFormField(
      controller: _notesController,
      decoration: const InputDecoration(
        labelText: 'Notes (optional)',
        border: OutlineInputBorder(),
      ),
      maxLines: 2,
    );
  }
}
