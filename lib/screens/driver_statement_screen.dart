import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // for debugPrint
import 'package:cloud_firestore/cloud_firestore.dart';

class DriverStatementScreen extends StatefulWidget {
  final String driverId;
  final String driverName;

  const DriverStatementScreen({
    super.key,
    required this.driverId,
    required this.driverName,
  });

  @override
  State<DriverStatementScreen> createState() => _DriverStatementScreenState();
}

class _DriverStatementScreenState extends State<DriverStatementScreen> {
  bool _loading = true;
  String _period = 'month'; // 'today', 'week', 'month', 'custom'
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();

  double _totalMargin = 0;
  double _totalExpenses = 0;
  double _totalExpected = 0;
  double _totalBanking = 0;
  double _totalVariance = 0;

  final Map<String, _DayBucket> _dayBuckets = {}; // keyed by 'yyyy-MM-dd'

  @override
  void initState() {
    super.initState();
    _setPeriodDates();
    _loadStatement();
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

  void _setPeriodDates() {
    final now = DateTime.now();
    final today = _dateOnly(now);

    switch (_period) {
      case 'today':
        _startDate = today;
        _endDate = today;
        break;
      case 'week':
        final weekday = today.weekday; // Monday=1 .. Sunday=7
        _startDate = today.subtract(Duration(days: weekday - 1));
        _endDate = _startDate.add(const Duration(days: 6));
        break;
      case 'month':
        _startDate = DateTime(today.year, today.month, 1);
        final nextMonth = DateTime(today.year, today.month + 1, 1);
        _endDate = nextMonth.subtract(const Duration(days: 1));
        break;
      case 'custom':
      // Keep current dates
        break;
    }
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _startDate = _dateOnly(picked);
        if (_endDate.isBefore(_startDate)) _endDate = _startDate;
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
    if (picked != null && mounted) {
      setState(() {
        _endDate = _dateOnly(picked);
        if (_startDate.isAfter(_endDate)) _startDate = _endDate;
      });
    }
  }

  Future<void> _loadStatement() async {
    setState(() {
      _loading = true;
      _totalMargin = 0;
      _totalExpenses = 0;
      _totalExpected = 0;
      _totalBanking = 0;
      _totalVariance = 0;
      _dayBuckets.clear();
    });

    final startDay = _dateOnly(_startDate);
    final endDay = _dateOnly(_endDate);

    // Ensure correct order
    final actualStart = startDay.isBefore(endDay) ? startDay : endDay;
    final actualEnd = startDay.isAfter(endDay) ? startDay : endDay;

    final startTs = Timestamp.fromDate(actualStart);
    final endTs = Timestamp.fromDate(actualEnd.add(const Duration(days: 1)));

    try {
      // 1) Trips
      final tripsSnap = await FirebaseFirestore.instance
          .collection('trips')
          .where('driverId', isEqualTo: widget.driverId)
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs)
          .get();

      for (final doc in tripsSnap.docs) {
        final data = doc.data();
        final dt = _readDate(data['date']);
        if (dt == null) continue;

        final dateKey = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

        final bucket = _dayBuckets.putIfAbsent(dateKey, () => _DayBucket());

        double margin;
        final marginRaw = data['margin'];
        if (marginRaw is num) {
          margin = marginRaw.toDouble();
        } else {
          final sales = (data['salesPrice'] is num) ? (data['salesPrice'] as num).toDouble() : 0.0;
          final cost = (data['costPrice'] is num) ? (data['costPrice'] as num).toDouble() : 0.0;
          margin = sales - cost;
        }

        bucket.margin += margin;
      }

      // 2) Expenses
      final expensesSnap = await FirebaseFirestore.instance
          .collection('expenses')
          .where('driverId', isEqualTo: widget.driverId)
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs)
          .get();

      for (final doc in expensesSnap.docs) {
        final data = doc.data();
        final dt = _readDate(data['date']);
        if (dt == null) continue;

        final dateKey = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        final bucket = _dayBuckets.putIfAbsent(dateKey, () => _DayBucket());

        final amount = (data['amount'] is num) ? (data['amount'] as num).toDouble() : 0.0;
        bucket.expenses += amount;
      }

      // 3) Banking
      final bankingSnap = await FirebaseFirestore.instance
          .collection('banking')
          .where('driverId', isEqualTo: widget.driverId)
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs)
          .get();

      for (final doc in bankingSnap.docs) {
        final data = doc.data();
        final dt = _readDate(data['date']);
        if (dt == null) continue;

        final dateKey = '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
        final bucket = _dayBuckets.putIfAbsent(dateKey, () => _DayBucket());

        final amount = (data['amount'] is num) ? (data['amount'] as num).toDouble() : 0.0;
        bucket.banking += amount;
      }

      // 4) Calculate expected/variance and totals
      double totalMargin = 0;
      double totalExpenses = 0;
      double totalExpected = 0;
      double totalBanking = 0;
      double totalVariance = 0;

      _dayBuckets.forEach((dateKey, bucket) {
        bucket.update();
        totalMargin += bucket.margin;
        totalExpenses += bucket.expenses;
        totalExpected += bucket.expected;
        totalBanking += bucket.banking;
        totalVariance += bucket.variance;
      });

      if (mounted) {
        setState(() {
          _totalMargin = totalMargin;
          _totalExpenses = totalExpenses;
          _totalExpected = totalExpected;
          _totalBanking = totalBanking;
          _totalVariance = totalVariance;
        });
      }
    } catch (e) {
      debugPrint('Error loading driver statement: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading statement: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.driverName} - Statement'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
        children: [
          _buildFilters(),
          const Divider(),
          _buildTotalsCard(),
          Expanded(child: _buildDayList()),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Today'),
                selected: _period == 'today',
                onSelected: (sel) {
                  if (!sel) return;
                  setState(() {
                    _period = 'today';
                    _setPeriodDates();
                  });
                  _loadStatement();
                },
              ),
              ChoiceChip(
                label: const Text('This week'),
                selected: _period == 'week',
                onSelected: (sel) {
                  if (!sel) return;
                  setState(() {
                    _period = 'week';
                    _setPeriodDates();
                  });
                  _loadStatement();
                },
              ),
              ChoiceChip(
                label: const Text('This month'),
                selected: _period == 'month',
                onSelected: (sel) {
                  if (!sel) return;
                  setState(() {
                    _period = 'month';
                    _setPeriodDates();
                  });
                  _loadStatement();
                },
              ),
              ChoiceChip(
                label: const Text('Custom'),
                selected: _period == 'custom',
                onSelected: (sel) {
                  if (!sel) return;
                  setState(() => _period = 'custom');
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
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
                  onPressed: _loading ? null : _loadStatement,
                  icon: _loading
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
      ),
    );
  }

  Widget _buildTotalsCard() {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Period Totals', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                Text('Margin: KES ${_totalMargin.toStringAsFixed(2)}'),
                Text('Expenses: KES ${_totalExpenses.toStringAsFixed(2)}'),
                Text('Expected Banking: KES ${_totalExpected.toStringAsFixed(2)}'),
                Text('Actual Banking: KES ${_totalBanking.toStringAsFixed(2)}'),
                Text(
                  'Variance: KES ${_totalVariance.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: _totalVariance >= 0 ? Colors.green : Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDayList() {
    if (_dayBuckets.isEmpty) {
      return const Center(child: Text('No transactions in this period'));
    }

    final sortedKeys = _dayBuckets.keys.toList()
      ..sort(); // yyyy-MM-dd sorts chronologically

    return ListView.builder(
      itemCount: sortedKeys.length,
      itemBuilder: (context, index) {
        final dateKey = sortedKeys[index];
        final bucket = _dayBuckets[dateKey]!;
        final date = DateTime.parse(dateKey);

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: ListTile(
            title: Text(_formatDate(date)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Margin: KES ${bucket.margin.toStringAsFixed(2)}'),
                Text('Expenses: KES ${bucket.expenses.toStringAsFixed(2)}'),
                Text('Expected Banking: KES ${bucket.expected.toStringAsFixed(2)}'),
                Text('Actual Banking: KES ${bucket.banking.toStringAsFixed(2)}'),
                Text(
                  'Variance: KES ${bucket.variance.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: bucket.variance >= 0 ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Private helper class for daily totals
class _DayBucket {
  double margin = 0.0;
  double expenses = 0.0;
  double banking = 0.0;
  double expected = 0.0;
  double variance = 0.0;

  void update() {
    expected = margin - expenses;
    variance = banking - expected;
  }
}