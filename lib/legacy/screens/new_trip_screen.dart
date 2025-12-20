import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class NewTripScreen extends StatefulWidget {
  const NewTripScreen({super.key});

  @override
  State<NewTripScreen> createState() => _NewTripScreenState();
}

class _NewTripScreenState extends State<NewTripScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _loadingUser = true;
  bool _loadingMaterials = true;
  bool _saving = false;

  // Date & trip number
  DateTime _date = DateTime.now();
  int? _tripNumber;

  // Record type: normal trip or "no trip"
  String _recordType = 'trip'; // 'trip' or 'no_trip'
  String _saleType = 'field'; // 'field' or 'office'

  // User / driver / vehicle context
  String? _driverId;
  String? _driverName;
  String? _linkedVehicleId;

  // Controllers
  final TextEditingController _driverNameController =
  TextEditingController();
  final TextEditingController _vehicleRegController =
  TextEditingController();
  final TextEditingController _itemDescriptionController =
  TextEditingController();
  final TextEditingController _invoiceNumberController =
  TextEditingController();
  final TextEditingController _deliveryNumberController =
  TextEditingController();
  final TextEditingController _deliveryLocationController =
  TextEditingController();
  final TextEditingController _costPriceController =
  TextEditingController();
  final TextEditingController _salesPriceController =
  TextEditingController();
  final TextEditingController _noTripReasonController =
  TextEditingController();

  // Materials (Type of goods)
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _materials = [];
  String? _selectedMaterialId;
  String? _selectedMaterialName;

  @override
  void initState() {
    super.initState();
    _date = DateTime.now();
    _loadUserContext();
    _loadMaterials();
  }

  @override
  void dispose() {
    _driverNameController.dispose();
    _vehicleRegController.dispose();
    _itemDescriptionController.dispose();
    _invoiceNumberController.dispose();
    _deliveryNumberController.dispose();
    _deliveryLocationController.dispose();
    _costPriceController.dispose();
    _salesPriceController.dispose();
    _noTripReasonController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  String _formatDate(DateTime d) {
    return DateFormat('yyyy-MM-dd').format(d);
  }

  DateTime _dateOnly(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _date = _dateOnly(picked);
      });
      // If you want per-day trip numbers, you can reload them here
      if (_driverId != null && _recordType == 'trip') {
        _loadNextTripNumber();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Load user context (driver + vehicle auto-fill)
  // ---------------------------------------------------------------------------

  Future<void> _loadUserContext() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _loadingUser = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No logged-in user. Please log in again.'),
        ),
      );
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      String? driverId;
      String? driverName = user.email;
      String? vehicleId;
      String? vehicleReg;

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        driverId = data['driverId'] as String?;
        driverName = data['name'] as String? ?? driverName;

        // These field names may differ in your project – adjust if needed
        vehicleId = data['linkedVehicleId'] as String?;
        vehicleReg = data['linkedVehicleReg'] as String?;
      }

      if (driverId == null) {
        setState(() {
          _loadingUser = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your user is not linked to a driver record. Contact admin.',
            ),
          ),
        );
        return;
      }

      setState(() {
        _driverId = driverId;
        _driverName = driverName;
        _linkedVehicleId = vehicleId;
        _driverNameController.text = driverName ?? '';
        _vehicleRegController.text = vehicleReg ?? '';
        _loadingUser = false;
      });

      // Load next trip number for today
      await _loadNextTripNumber();
    } catch (e) {
      debugPrint('Error loading user context in NewTripScreen: $e');
      setState(() {
        _loadingUser = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading user info: $e')),
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Load materials (Type of Goods) from Firestore
  // ---------------------------------------------------------------------------

  Future<void> _loadMaterials() async {
    setState(() {
      _loadingMaterials = true;
      _materials = [];
    });

    try {
      final snap = await FirebaseFirestore.instance
          .collection('materials')
          .orderBy('name')
          .get();

      setState(() {
        _materials = snap.docs;
      });
    } catch (e) {
      debugPrint('Error loading materials: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading materials: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingMaterials = false;
        });
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Optional: Load next trip number for that driver & date
  // ---------------------------------------------------------------------------

  Future<void> _loadNextTripNumber() async {
    if (_driverId == null) return;

    try {
      final dayStart = _dateOnly(_date);
      final dayEnd = dayStart.add(const Duration(days: 1));

      final startTs = Timestamp.fromDate(dayStart);
      final endTs = Timestamp.fromDate(dayEnd);

      final snap = await FirebaseFirestore.instance
          .collection('trips')
          .where('driverId', isEqualTo: _driverId)
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs)
          .get();

      final count = snap.docs.length;
      setState(() {
        _tripNumber = count + 1;
      });
    } catch (e) {
      // If index not created, or any other error, just fall back to 1
      debugPrint('Error loading next trip number: $e');
      setState(() {
        _tripNumber ??= 1;
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Margin preview
  // ---------------------------------------------------------------------------

  double _currentMargin() {
    final c = double.tryParse(_costPriceController.text.trim());
    final s = double.tryParse(_salesPriceController.text.trim());
    if (c == null || s == null) return 0;
    return s - c;
  }

  // ---------------------------------------------------------------------------
  // Save trip / no-trip
  // ---------------------------------------------------------------------------

  Future<void> _saveTrip() async {
    if (_saving) return;

    if (_driverId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your user is not linked to a driver. Contact admin.'),
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    bool success = false;

    try {
      setState(() {
        _saving = true;
      });

      final now = DateTime.now();
      final dateOnly = _dateOnly(_date);

      final uid = FirebaseAuth.instance.currentUser?.uid;

      final baseData = <String, dynamic>{
        'companyId': 'default',
        'createdByUid': uid,
        'source': 'online',
        'driverId': _driverId,
        'driverName': _driverName ?? '',
        'vehicleId': _linkedVehicleId,
        'vehicleReg': _vehicleRegController.text.trim(),
        'date': Timestamp.fromDate(dateOnly),
        'dateString': dateOnly.toIso8601String(),
        'createdAt': Timestamp.fromDate(now),
        'updatedAt': Timestamp.fromDate(now),
        'recordType': _recordType, // 'trip' or 'no_trip'
        'saleType': _saleType, // 'field' or 'office'
      };

      Map<String, dynamic> payload = {};

      if (_recordType == 'no_trip') {
        // ---------------- NO TRIP DAY ----------------
        final reason = _noTripReasonController.text.trim();

        if (reason.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please enter a reason for no trip.'),
            ),
          );
          return;
        }

        payload = {
          ...baseData,
          'tripNumber': 0,
          'typeOfGoodsId': null,
          'typeOfGoodsName': null,
          'typeOfGoods': null,
          'itemDescription': null,
          'invoiceNumber': null,
          'deliveryNumber': null,
          'deliveryLocation': null,
          'costPrice': 0.0,
          'salesPrice': 0.0,
          'margin': 0.0,
          'reasonNoTrip': reason,
          'hasTrip': false,
        };
      } else {
        // ---------------- NORMAL TRIP ----------------
        if (_selectedMaterialId == null || _selectedMaterialName == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please select Type of Goods.'),
            ),
          );
          return;
        }

        final costText = _costPriceController.text.trim();
        final salesText = _salesPriceController.text.trim();

        if (costText.isEmpty || salesText.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  'Please enter both Cost Price and Sales Price for the trip.'),
            ),
          );
          return;
        }

        double cost;
        double sales;

        try {
          cost = double.parse(costText);
          sales = double.parse(salesText);
        } catch (_) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cost and Sales must be valid numbers.'),
            ),
          );
          return;
        }

        final margin = sales - cost;
        final tripNumber = _tripNumber ?? 1;

        payload = {
          ...baseData,
          'tripNumber': tripNumber,
          'typeOfGoodsId': _selectedMaterialId,
          'typeOfGoodsName': _selectedMaterialName,
          'typeOfGoods': _selectedMaterialName,
          'itemDescription': _itemDescriptionController.text.trim(),
          'invoiceNumber': _invoiceNumberController.text.trim(),
          'deliveryNumber': _deliveryNumberController.text.trim(),
          'deliveryLocation': _deliveryLocationController.text.trim(),
          'costPrice': cost,
          'salesPrice': sales,
          'margin': margin,
          'reasonNoTrip': null,
          'hasTrip': true,
        };
      }

      // Single Firestore write – Firestore will handle offline caching/sync
      await FirebaseFirestore.instance.collection('trips').add(payload);

      success = true;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_recordType == 'no_trip'
              ? 'No-trip day recorded successfully.'
              : 'Trip saved successfully.'),
        ),
      );
    } catch (e) {
      debugPrint('Error saving trip: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving trip: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }

    if (success && mounted) {
      Navigator.of(context).pop();
    }
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final loading = _loadingUser || _loadingMaterials;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Record New Trip'),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeaderCard(),
              const SizedBox(height: 16),
              _buildRecordTypeToggle(),
              const SizedBox(height: 16),
              if (_recordType == 'trip') _buildTripFields(),
              if (_recordType == 'no_trip') _buildNoTripFields(),
              const SizedBox(height: 24),
              _buildSaveButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.person, size: 28),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _driverName ?? 'Driver',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.calendar_today, size: 16),
                const SizedBox(width: 4),
                Text('Date: ${_formatDate(_date)}'),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _pickDate,
                  child: const Text('Change'),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.local_shipping, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    _vehicleRegController.text.isEmpty
                        ? 'Vehicle: (not set)'
                        : 'Vehicle: ${_vehicleRegController.text}',
                  ),
                ),
              ],
            ),
            if (_recordType == 'trip' && _tripNumber != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Trip No (today): $_tripNumber',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecordTypeToggle() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const Text(
              'Record Type:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 12),
            ChoiceChip(
              label: const Text('Trip'),
              selected: _recordType == 'trip',
              onSelected: (sel) {
                if (!sel) return;
                setState(() {
                  _recordType = 'trip';
                });
                if (_driverId != null) {
                  _loadNextTripNumber();
                }
              },
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: const Text('No Trip'),
              selected: _recordType == 'no_trip',
              onSelected: (sel) {
                if (!sel) return;
                setState(() {
                  _recordType = 'no_trip';
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sale type
        DropdownButtonFormField<String>(
          decoration: const InputDecoration(
            labelText: 'Sale Type',
            border: OutlineInputBorder(),
          ),
          initialValue: _saleType,
          items: const [
            DropdownMenuItem(
              value: 'field',
              child: Text('Field sale'),
            ),
            DropdownMenuItem(
              value: 'office',
              child: Text('Office sale'),
            ),
          ],
          onChanged: (value) {
            if (value == null) return;
            setState(() {
              _saleType = value;
            });
          },
        ),
        const SizedBox(height: 12),

        // Type of goods
        DropdownButtonFormField<String>(
          decoration: const InputDecoration(
            labelText: 'Type of Goods',
            border: OutlineInputBorder(),
          ),
          initialValue: _selectedMaterialId,
          items: _materials
              .map(
                (doc) => DropdownMenuItem<String>(
              value: doc.id,
              child: Text(
                (doc.data()['name'] as String?) ?? doc.id,
              ),
            ),
          )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            final match = _materials.firstWhere(
                  (m) => m.id == value,
            );
            final name =
                (match.data()['name'] as String?) ?? match.id;
            setState(() {
              _selectedMaterialId = value;
              _selectedMaterialName = name;
            });
          },
          validator: (value) {
            if (_recordType != 'trip') return null;
            if (value == null || value.isEmpty) {
              return 'Select type of goods';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),

        // Optional description
        TextFormField(
          controller: _itemDescriptionController,
          decoration: const InputDecoration(
            labelText: 'Item Description (optional)',
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        const SizedBox(height: 12),

        // Invoice & Delivery
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _invoiceNumberController,
                decoration: const InputDecoration(
                  labelText: 'Invoice Number',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                controller: _deliveryNumberController,
                decoration: const InputDecoration(
                  labelText: 'Delivery Note Number',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Delivery location
        TextFormField(
          controller: _deliveryLocationController,
          decoration: const InputDecoration(
            labelText: 'Delivery Location',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (_recordType != 'trip') return null;
            if (value == null || value.trim().isEmpty) {
              return 'Enter delivery location';
            }
            return null;
          },
        ),
        const SizedBox(height: 12),

        // Cost & Sales
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _costPriceController,
                keyboardType:
                const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Cost Price (KES)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (_recordType != 'trip') return null;
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter cost price';
                  }
                  if (double.tryParse(value.trim()) == null) {
                    return 'Invalid number';
                  }
                  return null;
                },
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                controller: _salesPriceController,
                keyboardType:
                const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Sales Price (KES)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (_recordType != 'trip') return null;
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter sales price';
                  }
                  if (double.tryParse(value.trim()) == null) {
                    return 'Invalid number';
                  }
                  return null;
                },
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Margin (Sales - Cost): KES ${_currentMargin().toStringAsFixed(2)}',
          style: const TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildNoTripFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          elevation: 1,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Use this option when there were no trips for the day, '
                  'for example:\n- Vehicle breakdown\n- No work / bad day\n- Driver off duty\n\n'
                  'Driver and vehicle will be recorded automatically with date.',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _noTripReasonController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Reason for no trip',
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (_recordType != 'no_trip') return null;
            if (value == null || value.trim().isEmpty) {
              return 'Please give a reason for no trip';
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _saving ? null : _saveTrip,
        icon: _saving
            ? const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
          ),
        )
            : const Icon(Icons.save),
        label: Text(
          _recordType == 'no_trip'
              ? 'Save No-Trip Day'
              : 'Save Trip',
        ),
      ),
    );
  }
}
