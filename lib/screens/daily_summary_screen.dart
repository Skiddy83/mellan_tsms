import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

class DailySummaryScreen extends StatefulWidget {
  const DailySummaryScreen({super.key});

  @override
  State<DailySummaryScreen> createState() => _DailySummaryScreenState();
}

class _DailySummaryScreenState extends State<DailySummaryScreen> {
  bool _loadingContext = true;
  bool _loadingData = false;

  String? _currentRole;
  String? _userDriverId;
  String? _userDriverName;

  // For admin/office filters
  String? _selectedDriverId;
  String? _selectedDriverName;

  // Office scope: all drivers vs single driver
  bool _officeAllDrivers = true;

  // Single-day + range mode
  bool _useRange = false;
  DateTime _selectedDate = DateTime.now();
  DateTime _rangeStart = DateTime.now();
  DateTime _rangeEnd = DateTime.now();

  // Show/hide details
  bool _showDetails = true;

  // Summary values
  int _tripCount = 0;
  double _totalTripSales = 0;
  double _totalTripCost = 0;

  int _expenseCount = 0;
  double _totalExpenses = 0;

  int _bankingCount = 0;
  double _totalBanking = 0;

  // For “all drivers” / admin info
  int _driversInvolved = 0;
  int _vehiclesInvolved = 0;

  bool _hasLoadedSummaryOnce = false;

  // Line-item details
  List<_TripItem> _tripItems = [];
  List<_ExpenseItem> _expenseItems = [];
  List<_BankingItem> _bankingItems = [];

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  Future<void> _loadUserContext() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _currentRole = 'driver';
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
        final driverDoc = await FirebaseFirestore.instance
            .collection('drivers')
            .doc(driverId)
            .get();
        if (driverDoc.exists) {
          final d = driverDoc.data() as Map<String, dynamic>;
          driverName = d['fullName'] as String? ?? '';
        }
      }

      final now = DateTime.now();
      setState(() {
        _currentRole = role;
        _userDriverId = driverId;
        _userDriverName = driverName;
        _loadingContext = false;

        _selectedDate = DateTime(now.year, now.month, now.day);
        _rangeStart = _selectedDate;
        _rangeEnd = _selectedDate;

        if (role == 'driver') {
          // driver scope always “single driver = me”
          _selectedDriverId = driverId;
          _selectedDriverName = driverName;
        } else {
          // office/admin default to ALL drivers
          _officeAllDrivers = true;
          _selectedDriverId = null;
          _selectedDriverName = null;
        }
      });

      // Initial summary load:
      // Drivers: load their own.
      // Office/Admin: load all drivers for today by default.
      await _loadSummary();
    } catch (_) {
      setState(() {
        _currentRole = 'driver';
        _userDriverId = null;
        _userDriverName = null;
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

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _dateMatches(DateTime dt) {
    final d = _dateOnly(dt);
    if (!_useRange) {
      return _isSameDay(d, _selectedDate);
    } else {
      final start = _dateOnly(_rangeStart);
      final end = _dateOnly(_rangeEnd);
      return !d.isBefore(start) && !d.isAfter(end);
    }
  }

  DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return null;
  }

  Future<void> _pickSingleDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      setState(() {
        _selectedDate = _dateOnly(picked);
        _rangeStart = _selectedDate;
        _rangeEnd = _selectedDate;
      });
      await _loadSummary();
    }
  }

  Future<void> _pickRange() async {
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: _rangeStart,
        end: _rangeEnd,
      ),
    );

    if (result != null) {
      setState(() {
        _rangeStart = _dateOnly(result.start);
        _rangeEnd = _dateOnly(result.end);
      });
      await _loadSummary();
    }
  }

  Future<void> _loadSummary() async {
    final role = _currentRole ?? 'driver';

    bool allDriversScope = false;
    String? driverIdForFilter;
    String? driverNameForFilter;

    if (role == 'driver') {
      driverIdForFilter = _userDriverId;
      driverNameForFilter = _userDriverName;
    } else {
      if (_officeAllDrivers) {
        // Office/Admin: ALL drivers
        allDriversScope = true;
        driverIdForFilter = null;
        driverNameForFilter = 'All drivers';
      } else {
        // Office/Admin: Single driver
        driverIdForFilter = _selectedDriverId;
        driverNameForFilter = _selectedDriverName;
      }
    }

    if (!allDriversScope &&
        (driverIdForFilter == null || driverIdForFilter.isEmpty)) {
      // No driver selected in "single driver" mode
      setState(() {
        _tripCount = 0;
        _totalTripSales = 0;
        _totalTripCost = 0;
        _expenseCount = 0;
        _totalExpenses = 0;
        _bankingCount = 0;
        _totalBanking = 0;
        _driversInvolved = 0;
        _vehiclesInvolved = 0;
        _tripItems = [];
        _expenseItems = [];
        _bankingItems = [];
        _hasLoadedSummaryOnce = true;
      });
      return;
    }

    // ------------------------------
    // 1) Compute date range [start, end)
    // ------------------------------
    final DateTime startDay;
    final DateTime endDayExclusive;

    if (_useRange) {
      final s = _dateOnly(_rangeStart);
      final e = _dateOnly(_rangeEnd);
      // make sure startDay <= endDay
      final first = s.isBefore(e) ? s : e;
      final last = s.isAfter(e) ? s : e;
      startDay = first;
      endDayExclusive = last.add(const Duration(days: 1));
    } else {
      final d = _dateOnly(_selectedDate);
      startDay = d;
      endDayExclusive = d.add(const Duration(days: 1));
    }

    final Timestamp startTs = Timestamp.fromDate(startDay);
    final Timestamp endTs = Timestamp.fromDate(endDayExclusive);

    setState(() {
      _loadingData = true;
    });

    try {
      _tripItems = [];
      _expenseItems = [];
      _bankingItems = [];

      final driverIdsSeen = <String>{};
      final vehicleIdsSeen = <String>{};

      // ------------------------------
      // 2) TRIPS
      // ------------------------------
      Query tripsQuery = FirebaseFirestore.instance
          .collection('trips')
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs);

      if (!allDriversScope && driverIdForFilter != null) {
        tripsQuery =
            tripsQuery.where('driverId', isEqualTo: driverIdForFilter);
      }

      final tripsSnap = await tripsQuery.get();
      int tripCount = 0;
      double totalTripSales = 0;
      double totalTripCost = 0;

      for (final doc in tripsSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final dt = _readDate(data['date']);
        if (dt == null) continue;
        // Extra safety: keep using the existing helper
        if (!_dateMatches(dt)) continue;

        final driverId = data['driverId'] as String? ?? '';
        final driverName = data['driverName'] as String? ?? '';
        final vehicleId = data['vehicleId'] as String? ?? '';
        final vehicleReg = data['vehicleReg'] as String? ?? '';

        if (driverId.isNotEmpty) driverIdsSeen.add(driverId);
        if (vehicleId.isNotEmpty) vehicleIdsSeen.add(vehicleId);

        final salesRaw = data['salesPrice'];
        final costRaw = data['costPrice'];

        final sales = salesRaw is num
            ? salesRaw.toDouble()
            : double.tryParse('$salesRaw') ?? 0;
        final cost = costRaw is num
            ? costRaw.toDouble()
            : double.tryParse('$costRaw') ?? 0;

        final tripNumberRaw = data['tripNumber'];
        int? tripNumber;
        if (tripNumberRaw is int) {
          tripNumber = tripNumberRaw;
        } else if (tripNumberRaw is String) {
          tripNumber = int.tryParse(tripNumberRaw);
        }

        final typeOfGoods = data['typeOfGoods'] as String? ?? '';
        final deliveryLocation = data['deliveryLocation'] as String? ?? '';

        _tripItems.add(
          _TripItem(
            date: dt,
            tripNumber: tripNumber,
            typeOfGoods: typeOfGoods,
            deliveryLocation: deliveryLocation,
            salesPrice: sales,
            costPrice: cost,
            driverName: driverName,
            vehicleReg: vehicleReg,
          ),
        );

        tripCount += 1;
        totalTripSales += sales;
        totalTripCost += cost;
      }

      _tripItems.sort((a, b) {
        final cmp = a.date.compareTo(b.date);
        if (cmp != 0) return cmp;
        if (a.tripNumber != null && b.tripNumber != null) {
          return a.tripNumber!.compareTo(b.tripNumber!);
        }
        return 0;
      });

      // ------------------------------
      // 3) EXPENSES
      // ------------------------------
      Query expensesQuery = FirebaseFirestore.instance
          .collection('expenses')
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs);

      if (!allDriversScope && driverIdForFilter != null) {
        expensesQuery =
            expensesQuery.where('driverId', isEqualTo: driverIdForFilter);
      }

      final expensesSnap = await expensesQuery.get();
      int expenseCount = 0;
      double totalExpenses = 0;

      for (final doc in expensesSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final dt = _readDate(data['date']);
        if (dt == null) continue;
        if (!_dateMatches(dt)) continue;

        final driverId = data['driverId'] as String? ?? '';
        final driverName = data['driverName'] as String? ?? '';
        final vehicleId = data['vehicleId'] as String? ?? '';
        final vehicleReg = data['vehicleReg'] as String? ?? '';

        if (driverId.isNotEmpty) driverIdsSeen.add(driverId);
        if (vehicleId.isNotEmpty) vehicleIdsSeen.add(vehicleId);

        final amountRaw = data['amount'];
        final amount = amountRaw is num
            ? amountRaw.toDouble()
            : double.tryParse('$amountRaw') ?? 0;

        final category = data['category'] as String? ?? '';
        final description = data['description'] as String? ?? '';
        final paidBy = data['paidBy'] as String? ?? '';

        _expenseItems.add(
          _ExpenseItem(
            date: dt,
            category: category,
            description: description,
            amount: amount,
            paidBy: paidBy,
            driverName: driverName,
            vehicleReg: vehicleReg,
          ),
        );

        expenseCount += 1;
        totalExpenses += amount;
      }

      _expenseItems.sort((a, b) => a.date.compareTo(b.date));

      // ------------------------------
      // 4) BANKING
      // ------------------------------
      Query bankingQuery = FirebaseFirestore.instance
          .collection('banking')
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs);

      if (!allDriversScope && driverIdForFilter != null) {
        bankingQuery =
            bankingQuery.where('driverId', isEqualTo: driverIdForFilter);
      }

      final bankingSnap = await bankingQuery.get();
      int bankingCount = 0;
      double totalBanking = 0;

      for (final doc in bankingSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final dt = _readDate(data['date']);
        if (dt == null) continue;
        if (!_dateMatches(dt)) continue;

        final driverId = data['driverId'] as String? ?? '';
        final driverName = data['driverName'] as String? ?? '';
        final vehicleId = data['vehicleId'] as String? ?? '';
        final vehicleReg = data['vehicleReg'] as String? ?? '';

        if (driverId.isNotEmpty) driverIdsSeen.add(driverId);
        if (vehicleId.isNotEmpty) vehicleIdsSeen.add(vehicleId);

        final amountRaw = data['amount'];
        final amount = amountRaw is num
            ? amountRaw.toDouble()
            : double.tryParse('$amountRaw') ?? 0;

        final bankAccount = data['bankAccount'] as String? ?? '';
        final paymentMethod = data['paymentMethod'] as String? ?? '';
        final reference = data['reference'] as String? ?? '';

        _bankingItems.add(
          _BankingItem(
            date: dt,
            bankAccount: bankAccount,
            paymentMethod: paymentMethod,
            reference: reference,
            amount: amount,
            driverName: driverName,
            vehicleReg: vehicleReg,
          ),
        );

        bankingCount += 1;
        totalBanking += amount;
      }

      _bankingItems.sort((a, b) => a.date.compareTo(b.date));

      if (mounted) {
        setState(() {
          _tripCount = tripCount;
          _totalTripSales = totalTripSales;
          _totalTripCost = totalTripCost;
          _expenseCount = expenseCount;
          _totalExpenses = totalExpenses;
          _bankingCount = bankingCount;
          _totalBanking = totalBanking;
          _driversInvolved = driverIdsSeen.length;
          _vehiclesInvolved = vehicleIdsSeen.length;
          _hasLoadedSummaryOnce = true;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading summary: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingData = false;
        });
      }
    }
  }


  Future<void> _exportToCsv() async {
    final role = _currentRole ?? 'driver';
    final allDriversScope = (role != 'driver') && _officeAllDrivers;

    if (!_hasLoadedSummaryOnce) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No data to export.')),
      );
      return;
    }

    final buffer = StringBuffer();

    // Header for context
    buffer.writeln('Mellan Logistics Daily/Range Summary');
    if (allDriversScope) {
      buffer.writeln('Scope,All drivers');
    } else {
      buffer.writeln(
          'Driver,${_selectedDriverName ?? _userDriverName ?? 'Unknown'}');
    }

    if (_useRange) {
      buffer.writeln(
          'Period,${_formatDate(_rangeStart)} to ${_formatDate(_rangeEnd)}');
    } else {
      buffer.writeln('Date,${_formatDate(_selectedDate)}');
    }
    buffer.writeln();

    // Trips
    buffer.writeln('TRIPS');
    buffer.writeln(
        'Date,Driver,Vehicle,TripNumber,TypeOfGoods,DeliveryLocation,SalesPriceKES,CostPriceKES,MarginKES');
    for (final t in _tripItems) {
      final margin = t.salesPrice - t.costPrice;
      buffer.writeln(
        '${_formatDate(t.date)},'
            '"${t.driverName.replaceAll('"', '""')}",'
            '"${t.vehicleReg.replaceAll('"', '""')}",'
            '${t.tripNumber ?? ''},'
            '"${t.typeOfGoods.replaceAll('"', '""')}",'
            '"${t.deliveryLocation.replaceAll('"', '""')}",'
            '${t.salesPrice.toStringAsFixed(2)},'
            '${t.costPrice.toStringAsFixed(2)},'
            '${margin.toStringAsFixed(2)}',
      );
    }
    buffer.writeln(
        ',,,,,,TotalSales,${_totalTripSales.toStringAsFixed(2)}');
    buffer.writeln(
        ',,,,,,TotalCost,${_totalTripCost.toStringAsFixed(2)}');
    final grossMargin = _totalTripSales - _totalTripCost;
    buffer.writeln(
        ',,,,,,GrossMargin,${grossMargin.toStringAsFixed(2)}');
    buffer.writeln();

    // Expenses
    buffer.writeln('EXPENSES');
    buffer.writeln(
        'Date,Driver,Vehicle,Category,Description,PaidBy,AmountKES');
    for (final e in _expenseItems) {
      buffer.writeln(
        '${_formatDate(e.date)},'
            '"${e.driverName.replaceAll('"', '""')}",'
            '"${e.vehicleReg.replaceAll('"', '""')}",'
            '"${e.category.replaceAll('"', '""')}",'
            '"${e.description.replaceAll('"', '""')}",'
            '"${e.paidBy.replaceAll('"', '""')}",'
            '${e.amount.toStringAsFixed(2)}',
      );
    }
    buffer.writeln(',,,,,TotalExpenses,${_totalExpenses.toStringAsFixed(2)}');
    buffer.writeln();

    // Banking
    buffer.writeln('BANKING');
    buffer.writeln(
        'Date,Driver,Vehicle,BankAccount,PaymentMethod,Reference,AmountKES');
    for (final b in _bankingItems) {
      buffer.writeln(
        '${_formatDate(b.date)},'
            '"${b.driverName.replaceAll('"', '""')}",'
            '"${b.vehicleReg.replaceAll('"', '""')}",'
            '"${b.bankAccount.replaceAll('"', '""')}",'
            '"${b.paymentMethod.replaceAll('"', '""')}",'
            '"${b.reference.replaceAll('"', '""')}",'
            '${b.amount.toStringAsFixed(2)}',
      );
    }
    buffer.writeln(
        ',,,,,TotalBanking,${_totalBanking.toStringAsFixed(2)}');
    buffer.writeln();

    // Reconciliation
    final expectedBanking = grossMargin - _totalExpenses;
    final varianceBanking = _totalBanking - expectedBanking;
    buffer.writeln('RECONCILIATION');
    buffer.writeln(
        'ExpectedBankingKES,${expectedBanking.toStringAsFixed(2)}');
    buffer.writeln(
        'ActualBankingKES,${_totalBanking.toStringAsFixed(2)}');
    buffer.writeln(
        'VarianceKES,${varianceBanking.toStringAsFixed(2)}');

    final csvText = buffer.toString();

    await showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('CSV Export'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: SelectableText(
                csvText,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: csvText));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('CSV copied to clipboard')),
                  );
                }
              },
              child: const Text('Copy to clipboard'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingContext) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final role = _currentRole ?? 'driver';

    final grossMargin = _totalTripSales - _totalTripCost;
    final expectedBanking = grossMargin - _totalExpenses;
    final varianceBanking = _totalBanking - expectedBanking;
    final allDriversScope = (role != 'driver') && _officeAllDrivers;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          role == 'driver'
              ? 'My Daily / Range Summary'
              : 'Fleet Daily / Range Summary',
        ),
        actions: [
          IconButton(
            tooltip: 'Export to CSV',
            onPressed: _exportToCsv,
            icon: const Icon(Icons.file_download),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ROLE + SCOPE
            if (role == 'driver') ...[
              Text(
                'Driver: ${_userDriverName ?? 'Not linked'}',
                style: const TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 8),
            ] else ...[
              Text(
                'User role: ${role.toUpperCase()}',
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ChoiceChip(
                    label: const Text('All drivers'),
                    selected: _officeAllDrivers,
                    onSelected: (selected) async {
                      if (selected && !_officeAllDrivers) {
                        setState(() {
                          _officeAllDrivers = true;
                          _selectedDriverId = null;
                          _selectedDriverName = null;
                        });
                        await _loadSummary();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Single driver'),
                    selected: !_officeAllDrivers,
                    onSelected: (selected) async {
                      if (selected && _officeAllDrivers) {
                        setState(() {
                          _officeAllDrivers = false;
                        });
                        // Wait for user to choose driver; summary will load after selection
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!_officeAllDrivers)
                _buildDriverDropdownForOffice(),
              if (!_officeAllDrivers) const SizedBox(height: 12),
            ],

            // MODE: Single Day vs Range
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Single Day'),
                  selected: !_useRange,
                  onSelected: (selected) async {
                    if (selected && _useRange) {
                      setState(() {
                        _useRange = false;
                        _selectedDate = _rangeStart;
                      });
                      await _loadSummary();
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Date Range'),
                  selected: _useRange,
                  onSelected: (selected) async {
                    if (selected && !_useRange) {
                      setState(() {
                        _useRange = true;
                        _rangeStart = _selectedDate;
                        _rangeEnd = _selectedDate;
                      });
                      await _loadSummary();
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),

            // DATE / RANGE ROW
            if (!_useRange)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Date: ${_formatDate(_selectedDate)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickSingleDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: const Text('Change'),
                  ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'From: ${_formatDate(_rangeStart)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'To:   ${_formatDate(_rangeEnd)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickRange,
                    icon: const Icon(Icons.date_range, size: 18),
                    label: const Text('Change range'),
                  ),
                ],
              ),
            const SizedBox(height: 8),

            // SCOPE TEXT
            if (allDriversScope)
              Text(
                'Scope: ALL DRIVERS • $_driversInvolved drivers • $_vehiclesInvolved vehicles',
                style: const TextStyle(fontSize: 13),
              )
            else
              Text(
                'Scope: ${role == 'driver' ? 'Myself' : 'Driver: ${_selectedDriverName ?? 'Not selected'}'}',
                style: const TextStyle(fontSize: 13),
              ),
            const SizedBox(height: 8),

            // Show details switch
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Show line-item details',
                  style: TextStyle(fontSize: 14),
                ),
                Switch(
                  value: _showDetails,
                  onChanged: (val) {
                    setState(() {
                      _showDetails = val;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),

            if (_loadingData)
              const Center(child: CircularProgressIndicator())
            else if (!_hasLoadedSummaryOnce) ...[
              const Text(
                'Select date / range (and driver if in single driver mode) to view summary.',
                style: TextStyle(fontSize: 14),
              ),
            ] else if (!_officeAllDrivers &&
                (role != 'driver') &&
                (_selectedDriverId == null ||
                    _selectedDriverId!.isEmpty)) ...[
              const Text(
                'No driver selected.\nChoose a driver above to see summary.',
                style: TextStyle(color: Colors.red),
              ),
            ] else ...[
              _buildOverallSnapshotCard(
                grossMargin: grossMargin,
                expectedBanking: expectedBanking,
                varianceBanking: varianceBanking,
              ),
              const SizedBox(height: 8),
              _buildSummaryCards(
                grossMargin: grossMargin,
                expectedBanking: expectedBanking,
                varianceBanking: varianceBanking,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDriverDropdownForOffice() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('drivers')
          .orderBy('fullName')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Error loading drivers',
            style: TextStyle(color: Colors.red),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Text(
            'No drivers found. Please add drivers first.',
            style: TextStyle(color: Colors.red),
          );
        }

        return DropdownButtonFormField<String>(
          decoration: const InputDecoration(
            labelText: 'Driver',
            border: OutlineInputBorder(),
          ),
          initialValue: _selectedDriverId,
          items: docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final name = data['fullName'] ?? '';
            final employeeNo = data['employeeNo'] ?? '';
            final display =
            employeeNo.toString().isNotEmpty ? '$name ($employeeNo)' : name;

            return DropdownMenuItem<String>(
              value: doc.id,
              child: Text(display),
            );
          }).toList(),
          onChanged: (value) async {
            if (value == null) {
              setState(() {
                _selectedDriverId = null;
                _selectedDriverName = null;
              });
              return;
            }

            final docsNow = snapshot.data?.docs ?? [];
            final docMatch = docsNow.firstWhere(
                  (d) => d.id == value,
              orElse: () => docsNow.first,
            );
            final data = docMatch.data() as Map<String, dynamic>;
            final name = data['fullName'] ?? '';

            setState(() {
              _selectedDriverId = value;
              _selectedDriverName = name;
            });

            await _loadSummary();
          },
        );
      },
    );
  }

  Widget _buildOverallSnapshotCard({
    required double grossMargin,
    required double expectedBanking,
    required double varianceBanking,
  }) {
    return Card(
      color: Colors.blueGrey.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Daily / Range Snapshot',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                _miniStat(
                  title: 'Trips',
                  value: _tripCount.toString(),
                ),
                _miniStat(
                  title: 'Expenses',
                  value: 'KES ${_totalExpenses.toStringAsFixed(0)}',
                ),
                _miniStat(
                  title: 'Banked',
                  value: 'KES ${_totalBanking.toStringAsFixed(0)}',
                ),
                _miniStat(
                  title: 'Gross Margin',
                  value: 'KES ${grossMargin.toStringAsFixed(0)}',
                ),
                _miniStat(
                  title: 'Expected Banking',
                  value: 'KES ${expectedBanking.toStringAsFixed(0)}',
                ),
                _miniStat(
                  title: 'Variance',
                  value: 'KES ${varianceBanking.toStringAsFixed(0)}',
                  color: varianceBanking.abs() < 1
                      ? Colors.green
                      : Colors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat({
    required String title,
    required String value,
    Color? color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: color ?? Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCards({
    required double grossMargin,
    required double expectedBanking,
    required double varianceBanking,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // TRIPS CARD
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Trips',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Trips count: $_tripCount'),
                Text(
                    'Total Sales: KES ${_totalTripSales.toStringAsFixed(2)}'),
                Text(
                    'Total Cost: KES ${_totalTripCost.toStringAsFixed(2)}'),
                Text(
                  'Gross Margin: KES ${grossMargin.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: grossMargin >= 0 ? Colors.green : Colors.red,
                  ),
                ),
                const SizedBox(height: 8),
                if (_showDetails && _tripItems.isNotEmpty)
                  ExpansionTile(
                    title: Text(
                      'Show trip details (${_tripItems.length})',
                      style: const TextStyle(fontSize: 14),
                    ),
                    children: [
                      const Divider(),
                      ..._tripItems.map((item) {
                        final margin =
                            item.salesPrice - item.costPrice;
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${_formatDate(item.date)} • '
                                'Trip ${item.tripNumber ?? '-'}: '
                                '${item.typeOfGoods} → ${item.deliveryLocation}',
                          ),
                          subtitle: Text(
                            'Driver: ${item.driverName.isEmpty ? '-' : item.driverName}   '
                                'Vehicle: ${item.vehicleReg.isEmpty ? '-' : item.vehicleReg}\n'
                                'Sales: KES ${item.salesPrice.toStringAsFixed(2)}   '
                                'Cost: KES ${item.costPrice.toStringAsFixed(2)}   '
                                'Margin: KES ${margin.toStringAsFixed(2)}',
                          ),
                        );
                      }),
                    ],
                  )
                else if (_tripCount == 0)
                  const Text(
                    'No trips recorded for this selection.',
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // EXPENSES CARD
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Expenses',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Expense count: $_expenseCount'),
                Text(
                    'Total Expenses: KES ${_totalExpenses.toStringAsFixed(2)}'),
                const SizedBox(height: 8),
                if (_showDetails && _expenseItems.isNotEmpty)
                  ExpansionTile(
                    title: Text(
                      'Show expense details (${_expenseItems.length})',
                      style: const TextStyle(fontSize: 14),
                    ),
                    children: [
                      const Divider(),
                      ..._expenseItems.map((item) {
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${_formatDate(item.date)} • '
                                '${item.category} - KES ${item.amount.toStringAsFixed(2)}',
                          ),
                          subtitle: Text(
                            'Driver: ${item.driverName.isEmpty ? '-' : item.driverName}   '
                                'Vehicle: ${item.vehicleReg.isEmpty ? '-' : item.vehicleReg}\n'
                                'Paid by: ${item.paidBy.isEmpty ? 'N/A' : item.paidBy}\n'
                                'Description: ${item.description.isEmpty ? '-' : item.description}',
                          ),
                        );
                      }),
                    ],
                  )
                else if (_expenseCount == 0)
                  const Text(
                    'No expenses recorded for this selection.',
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // BANKING CARD
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Banking',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Deposits count: $_bankingCount'),
                Text(
                    'Total Banking: KES ${_totalBanking.toStringAsFixed(2)}'),
                const SizedBox(height: 8),
                if (_showDetails && _bankingItems.isNotEmpty)
                  ExpansionTile(
                    title: Text(
                      'Show banking details (${_bankingItems.length})',
                      style: const TextStyle(fontSize: 14),
                    ),
                    children: [
                      const Divider(),
                      ..._bankingItems.map((item) {
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${_formatDate(item.date)} • '
                                'KES ${item.amount.toStringAsFixed(2)} • ${item.bankAccount}',
                          ),
                          subtitle: Text(
                            'Driver: ${item.driverName.isEmpty ? '-' : item.driverName}   '
                                'Vehicle: ${item.vehicleReg.isEmpty ? '-' : item.vehicleReg}\n'
                                'Method: ${item.paymentMethod}\n'
                                'Ref: ${item.reference}',
                          ),
                        );
                      }),
                    ],
                  )
                else if (_bankingCount == 0)
                  const Text(
                    'No banking records for this selection.',
                    style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // RECONCILIATION CARD
        Card(
          color: Colors.grey.shade100,
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reconciliation',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Expected Banking = Gross Margin - Total Expenses',
                  style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                ),
                const SizedBox(height: 4),
                Text(
                    'Expected Banking: KES ${expectedBanking.toStringAsFixed(2)}'),
                Text(
                  'Actual Banking:   KES ${_totalBanking.toStringAsFixed(2)}',
                ),
                Text(
                  'Variance (Actual - Expected): KES ${varianceBanking.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color:
                    varianceBanking.abs() < 1 ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ---- Helper classes for line items ----

class _TripItem {
  final DateTime date;
  final int? tripNumber;
  final String typeOfGoods;
  final String deliveryLocation;
  final double salesPrice;
  final double costPrice;
  final String driverName;
  final String vehicleReg;

  _TripItem({
    required this.date,
    required this.tripNumber,
    required this.typeOfGoods,
    required this.deliveryLocation,
    required this.salesPrice,
    required this.costPrice,
    required this.driverName,
    required this.vehicleReg,
  });
}

class _ExpenseItem {
  final DateTime date;
  final String category;
  final String description;
  final double amount;
  final String paidBy;
  final String driverName;
  final String vehicleReg;

  _ExpenseItem({
    required this.date,
    required this.category,
    required this.description,
    required this.amount,
    required this.paidBy,
    required this.driverName,
    required this.vehicleReg,
  });
}

class _BankingItem {
  final DateTime date;
  final String bankAccount;
  final String paymentMethod;
  final String reference;
  final double amount;
  final String driverName;
  final String vehicleReg;

  _BankingItem({
    required this.date,
    required this.bankAccount,
    required this.paymentMethod,
    required this.reference,
    required this.amount,
    required this.driverName,
    required this.vehicleReg,
  });
}
