import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DriverTripsSummaryScreen extends StatefulWidget {
  const DriverTripsSummaryScreen({super.key});

  @override
  State<DriverTripsSummaryScreen> createState() =>
      _DriverTripsSummaryScreenState();
}

class _DriverTripsSummaryScreenState extends State<DriverTripsSummaryScreen> {
  bool _loadingUser = true;
  bool _loadingTrips = false;

  String? _driverId;
  String? _driverName;

  String _period = 'today'; // today, week, month, custom
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();

  List<QueryDocumentSnapshot> _trips = [];
  int _tripCount = 0;
  double _totalCost = 0;
  double _totalSales = 0;
  double _totalMargin = 0;

  @override
  void initState() {
    super.initState();
    final today = _dateOnly(DateTime.now());
    _startDate = today;
    _endDate = today;
    _loadUserContext();
  }

  DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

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

  bool _isInRange(DateTime dt) {
    final d = _dateOnly(dt);
    return !d.isBefore(_startDate) && !d.isAfter(_endDate);
  }

  void _setPeriodDates() {
    final now = DateTime.now();
    final today = _dateOnly(now);

    if (_period == 'today') {
      _startDate = today;
      _endDate = today;
    } else if (_period == 'week') {
      final weekday = today.weekday; // Monday=1..Sunday=7
      _startDate = today.subtract(Duration(days: weekday - 1));
      _endDate = _startDate.add(const Duration(days: 6));
    } else if (_period == 'month') {
      _startDate = DateTime(today.year, today.month, 1);
      final nextMonth = DateTime(today.year, today.month + 1, 1);
      _endDate = nextMonth.subtract(const Duration(days: 1));
    } else {
      // custom: do nothing
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _startDate = _dateOnly(picked);
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      });
    }
  }

  Future<void> _pickEndDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _endDate = _dateOnly(picked);
        if (_startDate.isAfter(_endDate)) {
          _startDate = _endDate;
        }
      });
    }
  }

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

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        driverId = data['driverId'] as String?;
        driverName = data['name'] as String? ?? driverName;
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
        _loadingUser = false;
      });

      await _loadTrips();
    } catch (e) {
      debugPrint('Error loading user context in DriverTripsSummaryScreen: $e');
      setState(() {
        _loadingUser = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error loading user info: $e')),
      );
    }
  }

  Future<void> _loadTrips() async {
    if (_driverId == null) {
      return;
    }

    setState(() {
      _loadingTrips = true;
      _trips = [];
      _tripCount = 0;
      _totalCost = 0;
      _totalSales = 0;
      _totalMargin = 0;
    });

    try {
      final snap = await FirebaseFirestore.instance
          .collection('trips')
          .where('driverId', isEqualTo: _driverId)
          .get();

      final filtered = <QueryDocumentSnapshot>[];
      int count = 0;
      double totalCost = 0;
      double totalSales = 0;
      double totalMargin = 0;

      for (final doc in snap.docs) {
        final data = doc.data();
        final dt = _readDate(data['date']);
        if (dt == null) continue;
        if (!_isInRange(dt)) continue;

        filtered.add(doc);

        // Check record type
        final recordType = (data['recordType'] as String?) ?? 'trip';

        // Only normal trips count toward totals and trip count
        if (recordType == 'trip') {
          count++;

          final costRaw = data['costPrice'];
          final salesRaw = data['salesPrice'];

          final cost = costRaw is num
              ? costRaw.toDouble()
              : double.tryParse('$costRaw') ?? 0;
          final sales = salesRaw is num
              ? salesRaw.toDouble()
              : double.tryParse('$salesRaw') ?? 0;

          final marginRaw = data['margin'];
          double margin;
          if (marginRaw is num) {
            margin = marginRaw.toDouble();
          } else {
            margin = sales - cost;
          }

          totalCost += cost;
          totalSales += sales;
          totalMargin += margin;
        }
      }

      filtered.sort((a, b) {
        final da = _readDate((a.data() as Map<String, dynamic>)['date']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        final db = _readDate((b.data() as Map<String, dynamic>)['date']) ??
            DateTime.fromMillisecondsSinceEpoch(0);
        return db.compareTo(da); // latest first
      });

      if (mounted) {
        setState(() {
          _trips = filtered;
          _tripCount = count;
          _totalCost = totalCost;
          _totalSales = totalSales;
          _totalMargin = totalMargin;
        });
      }
    } catch (e) {
      debugPrint('Error loading driver trips summary: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading trips: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingTrips = false;
        });
      }
    }
  }

  String _mapNoTripReason(String? code) {
    switch (code) {
      case 'breakdown':
        return 'Vehicle Breakdown';
      case 'no_work':
        return 'No Trips / No Work';
      case 'off_duty':
        return 'Driver Off Duty / Leave';
      case 'other':
        return 'Other';
      default:
        return 'Not specified';
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _driverName == null
        ? 'My Trip Summary'
        : 'My Trip Summary - ${_driverName!}';

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
      ),
      body: _loadingUser
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildFilters(),
            const SizedBox(height: 12),
            _buildSummaryCard(),
            const SizedBox(height: 8),
            Expanded(child: _buildTripList()),
          ],
        ),
      ),
    );
  }

  Widget _buildFilters() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Today'),
              selected: _period == 'today',
              onSelected: (selected) {
                if (!selected) return;
                setState(() {
                  _period = 'today';
                  _setPeriodDates();
                });
                _loadTrips();
              },
            ),
            ChoiceChip(
              label: const Text('This week'),
              selected: _period == 'week',
              onSelected: (selected) {
                if (!selected) return;
                setState(() {
                  _period = 'week';
                  _setPeriodDates();
                });
                _loadTrips();
              },
            ),
            ChoiceChip(
              label: const Text('This month'),
              selected: _period == 'month',
              onSelected: (selected) {
                if (!selected) return;
                setState(() {
                  _period = 'month';
                  _setPeriodDates();
                });
                _loadTrips();
              },
            ),
            ChoiceChip(
              label: const Text('Custom'),
              selected: _period == 'custom',
              onSelected: (selected) {
                if (!selected) return;
                setState(() {
                  _period = 'custom';
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_period == 'custom')
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _pickStartDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Start Date',
                      border: OutlineInputBorder(),
                    ),
                    child: Text(_formatDate(_startDate)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InkWell(
                  onTap: _pickEndDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'End Date',
                      border: OutlineInputBorder(),
                    ),
                    child: Text(_formatDate(_endDate)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _loadingTrips ? null : _loadTrips,
                icon: _loadingTrips
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.refresh),
              ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('From: ${_formatDate(_startDate)}'),
              Text('To: ${_formatDate(_endDate)}'),
            ],
          ),
      ],
    );
  }

  Widget _buildSummaryCard() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Summary for selected period',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Trips: $_tripCount'),
                Text('Total Cost: KES ${_totalCost.toStringAsFixed(2)}'),
                Text('Total Sales: KES ${_totalSales.toStringAsFixed(2)}'),
                Text(
                  'Margin: KES ${_totalMargin.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: _totalMargin >= 0 ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTripList() {
    if (_loadingTrips) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_trips.isEmpty) {
      return const Center(
        child: Text(
          'No trips found for this period.',
          textAlign: TextAlign.center,
        ),
      );
    }

    return ListView.builder(
      itemCount: _trips.length,
      itemBuilder: (context, index) {
        final doc = _trips[index];
        final data = doc.data() as Map<String, dynamic>;
        final dt = _readDate(data['date']) ??
            DateTime.fromMillisecondsSinceEpoch(0);

        final recordType = (data['recordType'] as String?) ?? 'trip';

        if (recordType == 'no_trip') {
          // NO TRIP CARD
          final driverName =
              (data['driverName'] as String?) ?? _driverName ?? '';
          final vehicleReg = (data['vehicleReg'] as String?) ?? '';
          final reasonCode = data['noTripReason'] as String?;
          final reasonLabel = _mapNoTripReason(reasonCode);
          final note = (data['noTripNote'] as String?) ?? '';

          return Card(
            color: Colors.orange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NO TRIP - ${_formatDate(dt)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('Driver: ${driverName.isEmpty ? '-' : driverName}'),
                  Text('Vehicle: ${vehicleReg.isEmpty ? '-' : vehicleReg}'),
                  const SizedBox(height: 4),
                  const Text('Trips: Nil'),
                  Text('Reason: $reasonLabel'),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Note: $note'),
                  ],
                ],
              ),
            ),
          );
        } else {
          // NORMAL TRIP CARD
          final typeOfGoodsName =
              (data['typeOfGoodsName'] as String?) ??
                  (data['typeOfGoods'] as String?) ??
                  (data['typeOfGoodsId'] as String?) ??
                  '';
          final itemDescription = data['itemDescription'] as String? ?? '';
          final location = data['deliveryLocation'] as String? ?? '';
          final invoice = data['invoiceNumber'] as String? ?? '';
          final vehicleReg = data['vehicleReg'] as String? ?? '';

          final costRaw = data['costPrice'];
          final salesRaw = data['salesPrice'];
          final cost = costRaw is num
              ? costRaw.toDouble()
              : double.tryParse('$costRaw') ?? 0;
          final sales = salesRaw is num
              ? salesRaw.toDouble()
              : double.tryParse('$salesRaw') ?? 0;

          final marginRaw = data['margin'];
          double margin;
          if (marginRaw is num) {
            margin = marginRaw.toDouble();
          } else {
            margin = sales - cost;
          }

          return Card(
            child: ListTile(
              title: Text(
                '${_formatDate(dt)} - ${location.isEmpty ? 'No location' : location}',
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (typeOfGoodsName.isNotEmpty)
                    Text('Goods: $typeOfGoodsName'),
                  if (itemDescription.isNotEmpty)
                    Text('Description: $itemDescription'),
                  if (vehicleReg.isNotEmpty) Text('Vehicle: $vehicleReg'),
                  if (invoice.isNotEmpty) Text('Invoice: $invoice'),
                  Text('Cost: KES ${cost.toStringAsFixed(2)}'),
                  Text('Sales: KES ${sales.toStringAsFixed(2)}'),
                  Text(
                    'Margin: KES ${margin.toStringAsFixed(2)}',
                    style: TextStyle(
                      color: margin >= 0 ? Colors.green : Colors.red,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
      },
    );
  }
}
