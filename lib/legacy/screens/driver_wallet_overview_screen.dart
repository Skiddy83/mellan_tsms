import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class DriverWalletOverviewScreen extends StatefulWidget {
  const DriverWalletOverviewScreen({super.key});

  @override
  State<DriverWalletOverviewScreen> createState() =>
      _DriverWalletOverviewScreenState();
}

class _DriverWalletOverviewScreenState
    extends State<DriverWalletOverviewScreen> {
  bool _loading = true;
  List<_DriverWalletRow> _rows = [];

  @override
  void initState() {
    super.initState();
    _loadWallets();
  }

  Future<void> _loadWallets() async {
    setState(() {
      _loading = true;
      _rows = [];
    });

    try {
      final driversSnap = await FirebaseFirestore.instance
          .collection('drivers')
          .orderBy('fullName')
          .get();

      final rows = <_DriverWalletRow>[];

      for (final d in driversSnap.docs) {
        final driverId = d.id;
        final data = d.data();
        final name = data['fullName'] as String? ?? '(No name)';

        double totalMargin = 0;
        double totalExpenses = 0;
        double totalBanking = 0;

        // TRIPS
        final tripsSnap = await FirebaseFirestore.instance
            .collection('trips')
            .where('driverId', isEqualTo: driverId)
            .get();

        for (final doc in tripsSnap.docs) {
          final t = doc.data();

          double margin;
          if (t.containsKey('margin')) {
            final marginRaw = t['margin'];
            margin = marginRaw is num
                ? marginRaw.toDouble()
                : double.tryParse('$marginRaw') ?? 0;
          } else {
            final salesRaw = t['salesPrice'];
            final costRaw = t['costPrice'];
            final sales = salesRaw is num
                ? salesRaw.toDouble()
                : double.tryParse('$salesRaw') ?? 0;
            final cost = costRaw is num
                ? costRaw.toDouble()
                : double.tryParse('$costRaw') ?? 0;
            margin = sales - cost;
          }

          totalMargin += margin;
        }

        // EXPENSES
        final expensesSnap = await FirebaseFirestore.instance
            .collection('expenses')
            .where('driverId', isEqualTo: driverId)
            .get();

        for (final doc in expensesSnap.docs) {
          final e = doc.data();
          final amountRaw = e['amount'];
          final amount = amountRaw is num
              ? amountRaw.toDouble()
              : double.tryParse('$amountRaw') ?? 0;
          totalExpenses += amount;
        }

        // BANKING
        final bankingSnap = await FirebaseFirestore.instance
            .collection('banking')
            .where('driverId', isEqualTo: driverId)
            .get();

        for (final doc in bankingSnap.docs) {
          final b = doc.data();
          final amountRaw = b['amount'];
          final amount = amountRaw is num
              ? amountRaw.toDouble()
              : double.tryParse('$amountRaw') ?? 0;
          totalBanking += amount;
        }

        final expected = totalMargin - totalExpenses;
        final wallet = totalBanking - expected;

        rows.add(
          _DriverWalletRow(
            driverId: driverId,
            name: name,
            margin: totalMargin,
            expenses: totalExpenses,
            expected: expected,
            banking: totalBanking,
            wallet: wallet,
          ),
        );
      }

      if (mounted) {
        setState(() {
          _rows = rows;
        });
      }
    } catch (e) {
      debugPrint('Error loading driver wallets: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading wallets: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  String _formatMoney(double value) {
    final sign = value >= 0 ? '' : '-';
    final absVal = value.abs().toStringAsFixed(2);
    return 'KES $sign$absVal';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Driver Wallet Overview'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _loadWallets,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
          ? const Center(
        child: Text(
          'No driver data found.',
          textAlign: TextAlign.center,
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(8),
        itemCount: _rows.length,
        itemBuilder: (context, index) {
          final row = _rows[index];
          final color =
          row.wallet >= 0 ? Colors.green : Colors.red;

          return Card(
            child: ListTile(
              title: Text(row.name),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Margin: ${_formatMoney(row.margin)}'),
                  Text('Expenses: ${_formatMoney(row.expenses)}'),
                  Text(
                      'Expected Banking: ${_formatMoney(row.expected)}'),
                  Text(
                      'Actual Banking: ${_formatMoney(row.banking)}'),
                  Text(
                    'Wallet: ${_formatMoney(row.wallet)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DriverWalletRow {
  final String driverId;
  final String name;
  final double margin;
  final double expenses;
  final double expected;
  final double banking;
  final double wallet;

  _DriverWalletRow({
    required this.driverId,
    required this.name,
    required this.margin,
    required this.expenses,
    required this.expected,
    required this.banking,
    required this.wallet,
  });
}
