import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Adjust this import if your path/name is different
import 'package:mellan_tsms/legacy/screens/new_banking_screen.dart';

class BankingScreen extends StatefulWidget {
  const BankingScreen({super.key});

  @override
  State<BankingScreen> createState() => _BankingScreenState();
}

class _BankingScreenState extends State<BankingScreen> {
  bool _loadingContext = true;
  String? _role;
  String? _driverId;
  String? _driverName;

  // Filters
  DateTime? _filterDate;
  final TextEditingController _filterBankController =
  TextEditingController();
  final TextEditingController _filterReferenceController =
  TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  @override
  void dispose() {
    _filterBankController.dispose();
    _filterReferenceController.dispose();
    super.dispose();
  }

  Future<void> _loadUserContext() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _role = 'driver';
        _loadingContext = false;
      });
      return;
    }

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      String role = 'driver';
      String? driverId;

      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        role = (data['role'] ?? 'driver') as String;
        driverId = data['driverId'] as String?;
      }

      String? driverName;
      if (driverId != null) {
        final dDoc = await FirebaseFirestore.instance
            .collection('drivers')
            .doc(driverId)
            .get();
        if (dDoc.exists) {
          final d = dDoc.data() as Map<String, dynamic>;
          driverName = d['fullName'] as String? ?? '';
        }
      }

      setState(() {
        _role = role;
        _driverId = driverId;
        _driverName = driverName;
        _loadingContext = false;
      });
    } catch (e) {
      debugPrint('Error loading user context in BankingScreen: $e');
      setState(() {
        _role = 'driver';
        _driverId = null;
        _driverName = null;
        _loadingContext = false;
      });
    }
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    return '$d-$m-$y';
  }

  DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  bool _matchesFilters(Map<String, dynamic> data) {
    final date = _readDate(data['date']);
    final bankAccount = (data['bankAccount'] ?? '') as String;
    final reference = (data['reference'] ?? '') as String;
    final paymentMethod = (data['paymentMethod'] ?? '') as String;

    // Date filter
    if (_filterDate != null && date != null) {
      if (_dateOnly(date) != _dateOnly(_filterDate!)) {
        return false;
      }
    }

    // Bank filter (match bank account or payment method)
    final bankFilter = _filterBankController.text.trim().toLowerCase();
    if (bankFilter.isNotEmpty) {
      final combined = ('$bankAccount $paymentMethod').toLowerCase();
      if (!combined.contains(bankFilter)) {
        return false;
      }
    }

    // Reference filter
    final refFilter = _filterReferenceController.text.trim().toLowerCase();
    if (refFilter.isNotEmpty) {
      if (!reference.toLowerCase().contains(refFilter)) {
        return false;
      }
    }

    return true;
  }

  Future<void> _pickFilterDate() async {
    final initialDate = _filterDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        _filterDate = _dateOnly(picked);
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _filterDate = null;
      _filterBankController.clear();
      _filterReferenceController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingContext) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final role = _role ?? 'driver';
    final isDriver = role == 'driver';

    Query bankingQuery = FirebaseFirestore.instance.collection('banking');

    if (isDriver && _driverId != null) {
      bankingQuery = bankingQuery.where('driverId', isEqualTo: _driverId);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(isDriver ? 'My Banking' : 'Banking'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(120),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _buildFilters(isDriver),
          ),
        ),
      ),
      floatingActionButton: isDriver
          ? FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const NewBankingScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Record Deposit'),
      )
          : null,
      body: StreamBuilder<QuerySnapshot>(
        stream: bankingQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text(
                  'Error loading banking records:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          var docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(
              child: Text('No banking records yet.'),
            );
          }

          // Apply filters in Dart
          docs = docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return _matchesFilters(data);
          }).toList();

          if (docs.isEmpty) {
            return const Center(
              child: Text('No banking records match the selected filters.'),
            );
          }

          // Sort by date descending
          docs.sort((a, b) {
            final ad =
            _readDate((a.data() as Map<String, dynamic>)['date']);
            final bd =
            _readDate((b.data() as Map<String, dynamic>)['date']);
            if (ad == null && bd == null) return 0;
            if (ad == null) return 1;
            if (bd == null) return -1;
            return bd.compareTo(ad); // newest first
          });

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;

              final date = _readDate(data['date']);

              final bankAccount = (data['bankAccount'] ?? '') as String;
              final paymentMethod =
              (data['paymentMethod'] ?? '') as String;
              final reference = (data['reference'] ?? '') as String;
              final vehicleReg = (data['vehicleReg'] ?? '') as String;
              final driverName = (data['driverName'] ?? '') as String;

              final amountRaw = data['amount'];
              final amount = amountRaw is num
                  ? amountRaw.toDouble()
                  : double.tryParse('$amountRaw') ?? 0;

              final title = 'KES ${amount.toStringAsFixed(2)}';

              final subtitleLines = <String>[];
              if (date != null) {
                subtitleLines.add('Date: ${_formatDate(date)}');
              }
              if (bankAccount.isNotEmpty) {
                subtitleLines.add('Account: $bankAccount');
              }
              if (paymentMethod.isNotEmpty) {
                subtitleLines.add('Method: $paymentMethod');
              }
              if (reference.isNotEmpty) {
                subtitleLines.add('Ref: $reference');
              }
              if (vehicleReg.isNotEmpty) {
                subtitleLines.add('Vehicle: $vehicleReg');
              }
              if (!isDriver && driverName.isNotEmpty) {
                subtitleLines.add('Driver: $driverName');
              }

              return ListTile(
                title: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(subtitleLines.join('\n')),
                isThreeLine: true,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildFilters(bool isDriver) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (isDriver && _driverName != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 4.0),
            child: Text(
              'Driver: $_driverName',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: _pickFilterDate,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade400),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _filterDate == null
                              ? 'All dates'
                              : _formatDate(_filterDate!),
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_filterDate != null)
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _filterDate = null;
                            });
                          },
                          child: const Icon(Icons.clear, size: 16),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Clear all filters',
              onPressed: _clearFilters,
              icon: const Icon(Icons.filter_alt_off),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _filterBankController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Filter by bank / method',
                  isDense: true,
                  border: OutlineInputBorder(),
                  contentPadding:
                  EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _filterReferenceController,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Filter by reference',
                  isDense: true,
                  border: OutlineInputBorder(),
                  contentPadding:
                  EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}
