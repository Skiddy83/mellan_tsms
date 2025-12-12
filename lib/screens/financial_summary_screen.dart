import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'; // for debugPrint
import 'package:cloud_firestore/cloud_firestore.dart';

class FinancialSummaryScreen extends StatefulWidget {
  const FinancialSummaryScreen({super.key});

  @override
  State<FinancialSummaryScreen> createState() => _FinancialSummaryScreenState();
}

class _FinancialSummaryScreenState extends State<FinancialSummaryScreen> {
  bool _loadingDrivers = true;
  bool _loadingSummary = false;

  List<QueryDocumentSnapshot> _drivers = [];
  String? _selectedDriverId; // null or 'all' means all drivers

  String _period = 'month'; // 'today', 'week', 'month', 'custom'

  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime.now();

  double _totalMargin = 0;
  double _totalExpenses = 0;
  double _totalExpected = 0;
  double _totalBanking = 0;
  double _totalVariance = 0;

  final Map<String, _DriverTotals> _driverTotals = {}; // keyed by driverId

  @override
  void initState() {
    super.initState();
    _setPeriodDates();
    _loadDrivers();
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
      // Keep current dates (user will pick them)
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
    if (picked != null && mounted) {
      setState(() {
        _endDate = _dateOnly(picked);
        if (_startDate.isAfter(_endDate)) {
          _startDate = _endDate;
        }
      });
    }
  }

  Future<void> _loadDrivers() async {
    setState(() => _loadingDrivers = true);
    try {
      final snap = await FirebaseFirestore.instance
          .collection('drivers')
          .orderBy('fullName')
          .get();
      if (mounted) {
        setState(() {
          _drivers = snap.docs;
        });
      }
      await _loadSummary();
    } catch (e) {
      debugPrint('Error loading drivers: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading drivers: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingDrivers = false);
      }
    }
  }

  Future<void> _loadSummary() async {
    setState(() {
      _loadingSummary = true;
      _totalMargin = 0;
      _totalExpenses = 0;
      _totalExpected = 0;
      _totalBanking = 0;
      _totalVariance = 0;
      _driverTotals.clear();
    });

    // Driver filter
    final filterDriverId =
    _selectedDriverId == null || _selectedDriverId == 'all' ? null : _selectedDriverId;

    // Date range [start, endExclusive)
    final startDay = _dateOnly(_startDate);
    final endDay = _dateOnly(_endDate);

    // Ensure start is always earlier than end
    final actualStart = startDay.isBefore(endDay) ? startDay : endDay;
    final actualEnd = startDay.isAfter(endDay) ? startDay : endDay;

    final startTs = Timestamp.fromDate(actualStart);
    final endTs = Timestamp.fromDate(actualEnd.add(const Duration(days: 1)));

    try {
      // 1) TRIPS → margin per driver
      Query tripsQuery = FirebaseFirestore.instance
          .collection('trips')
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs);
      if (filterDriverId != null) {
        tripsQuery = tripsQuery.where('driverId', isEqualTo: filterDriverId);
      }
      final tripsSnap = await tripsQuery.get();

      for (final doc in tripsSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final dt = _readDate(data['date']);
        if (dt == null || !_isInRange(dt)) continue;

        final driverId = data['driverId'] as String?;
        if (driverId == null) continue;

        double margin;
        final marginRaw = data['margin'];
        if (marginRaw is num) {
          margin = marginRaw.toDouble();
        } else {
          final salesRaw = data['salesPrice'];
          final costRaw = data['costPrice'];
          final sales = salesRaw is num ? salesRaw.toDouble() : double.tryParse('$salesRaw') ?? 0;
          final cost = costRaw is num ? costRaw.toDouble() : double.tryParse('$costRaw') ?? 0;
          margin = sales - cost;
        }

        final totals = _driverTotals.putIfAbsent(driverId, () => _DriverTotals());
        totals.margin += margin;
      }

      // 2) EXPENSES → per driver
      Query expensesQuery = FirebaseFirestore.instance
          .collection('expenses')
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs);
      if (filterDriverId != null) {
        expensesQuery = expensesQuery.where('driverId', isEqualTo: filterDriverId);
      }
      final expensesSnap = await expensesQuery.get();

      for (final doc in expensesSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final dt = _readDate(data['date']);
        if (dt == null || !_isInRange(dt)) continue;

        final driverId = data['driverId'] as String?;
        if (driverId == null) continue;

        final amountRaw = data['amount'];
        final amount = amountRaw is num ? amountRaw.toDouble() : double.tryParse('$amountRaw') ?? 0;

        final totals = _driverTotals.putIfAbsent(driverId, () => _DriverTotals());
        totals.expenses += amount;
      }

      // 3) BANKING → per driver
      Query bankingQuery = FirebaseFirestore.instance
          .collection('banking')
          .where('date', isGreaterThanOrEqualTo: startTs)
          .where('date', isLessThan: endTs);
      if (filterDriverId != null) {
        bankingQuery = bankingQuery.where('driverId', isEqualTo: filterDriverId);
      }
      final bankingSnap = await bankingQuery.get();

      for (final doc in bankingSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final dt = _readDate(data['date']);
        if (dt == null || !_isInRange(dt)) continue;

        final driverId = data['driverId'] as String?;
        if (driverId == null) continue;

        final amountRaw = data['amount'];
        final amount = amountRaw is num ? amountRaw.toDouble() : double.tryParse('$amountRaw') ?? 0;

        final totals = _driverTotals.putIfAbsent(driverId, () => _DriverTotals());
        totals.banking += amount;
      }

      // 4) Compute expected & variance per driver + grand totals
      double totalMargin = 0;
      double totalExpenses = 0;
      double totalExpected = 0;
      double totalBanking = 0;
      double totalVariance = 0;

      _driverTotals.forEach((driverId, totals) {
        totals.update(); // recalculate expected & variance
        totalMargin += totals.margin;
        totalExpenses += totals.expenses;
        totalExpected += totals.expected;
        totalBanking += totals.banking;
        totalVariance += totals.variance;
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
      debugPrint('Error loading financial summary: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading summary: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingSummary = false);
      }
    }
  }

  String _driverName(String driverId) {
    final matches = _drivers.where((d) => d.id == driverId).toList();
    if (matches.isEmpty) return driverId;

    try {
      final data = matches.first.data() as Map<String, dynamic>;
      return data['fullName'] as String? ?? driverId;
    } catch (_) {
      return driverId;
    }
  }

  String _buildCsv() {
    final buffer = StringBuffer();
    buffer.writeln(
      'Driver,Margin (KES),Expenses (KES),Expected Banking (KES),Actual Banking (KES),Wallet / Variance (KES)',
    );

    _driverTotals.forEach((driverId, totals) {
      buffer.writeln(
        '"${_driverName(driverId)}",'
            '${totals.margin.toStringAsFixed(2)},'
            '${totals.expenses.toStringAsFixed(2)},'
            '${totals.expected.toStringAsFixed(2)},'
            '${totals.banking.toStringAsFixed(2)},'
            '${totals.variance.toStringAsFixed(2)}',
      );
    });

    buffer.writeln();
    buffer.writeln(
      'TOTALS,'
          '${_totalMargin.toStringAsFixed(2)},'
          '${_totalExpenses.toStringAsFixed(2)},'
          '${_totalExpected.toStringAsFixed(2)},'
          '${_totalBanking.toStringAsFixed(2)},'
          '${_totalVariance.toStringAsFixed(2)}',
    );

    return buffer.toString();
  }

  Future<void> _showCsvDialog() async {
    final csv = _buildCsv();
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Financial Summary CSV'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(
                csv,
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
          actions: [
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial Summary'),
      ),
      body: _loadingDrivers
          ? const Center(child: CircularProgressIndicator())
          : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildFilters(),
            const SizedBox(height: 12),
            _buildTotalsCard(),
            const SizedBox(height: 8),
            Expanded(child: _buildPerDriverList()),
          ],
        ),
      ),
      floatingActionButton: _driverTotals.isEmpty
          ? null
          : FloatingActionButton.extended(
        onPressed: _showCsvDialog,
        icon: const Icon(Icons.download),
        label: const Text('Export CSV'),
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
                _loadSummary();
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
                _loadSummary();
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
                _loadSummary();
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
                onPressed: _loadingSummary ? null : _loadSummary,
                icon: _loadingSummary
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Icon(Icons.refresh),
                tooltip: 'Refresh',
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

        const SizedBox(height: 8),

        DropdownButtonFormField<String>(
          value: _selectedDriverId ?? 'all',
          decoration: const InputDecoration(
            labelText: 'Driver filter',
            border: OutlineInputBorder(),
          ),
          items: [
            const DropdownMenuItem<String>(
              value: 'all',
              child: Text('All drivers'),
            ),
            ..._drivers.map(
                  (d) => DropdownMenuItem<String>(
                value: d.id,
                child: Text(
                  (d.data() as Map<String, dynamic>)['fullName'] ?? '(No name)',
                ),
              ),
            ),
          ],
          onChanged: (value) {
            setState(() {
              _selectedDriverId = value == 'all' ? 'all' : value;
            });
            _loadSummary();
          },
        ),
      ],
    );
  }

  Widget _buildTotalsCard() {
    return Card(
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Totals for selected period',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text('Margin: KES ${_totalMargin.toStringAsFixed(2)}'),
                Text('Expenses: KES ${_totalExpenses.toStringAsFixed(2)}'),
                Text('Expected Banking: KES ${_totalExpected.toStringAsFixed(2)}'),
                Text('Actual Banking: KES ${_totalBanking.toStringAsFixed(2)}'),
                Text(
                  'Wallet / Variance: KES ${_totalVariance.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: _totalVariance >= 0 ? Colors.green : Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPerDriverList() {
    if (_loadingSummary) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_driverTotals.isEmpty) {
      return const Center(
        child: Text(
          'No data found for this period and filter.',
          textAlign: TextAlign.center,
        ),
      );
    }

    final entries = _driverTotals.entries.toList()
      ..sort((a, b) => _driverName(a.key)
          .toLowerCase()
          .compareTo(_driverName(b.key).toLowerCase()));

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final driverId = entries[index].key;
        final totals = entries[index].value;

        return Card(
          child: ListTile(
            title: Text(_driverName(driverId)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Margin: KES ${totals.margin.toStringAsFixed(2)}'),
                Text('Expenses: KES ${totals.expenses.toStringAsFixed(2)}'),
                Text('Expected Banking: KES ${totals.expected.toStringAsFixed(2)}'),
                Text('Actual Banking: KES ${totals.banking.toStringAsFixed(2)}'),
                Text(
                  'Wallet / Variance (period): KES ${totals.variance.toStringAsFixed(2)}',
                  style: TextStyle(
                    color: totals.variance >= 0 ? Colors.green : Colors.red,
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

// Private helper class for per-driver totals
class _DriverTotals {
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