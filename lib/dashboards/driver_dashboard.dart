import 'package:flutter/material.dart';

// Driver-facing screens
import '../legacy/screens/new_trip_screen.dart';
import '../legacy/screens/new_expense_screen.dart';
import '../legacy/screens/new_banking_screen.dart';
import '../legacy/screens/driver_trips_summary_screen.dart';

// Shared UI tile + grid
import '../widgets/dashboard_card.dart';

class DriverDashboard extends StatelessWidget {
  final Widget walletCard;

  const DriverDashboard({
    super.key,
    required this.walletCard,
  });

  @override
  Widget build(BuildContext context) {
    // IMPORTANT: No Scaffold here. HomeScreen owns the AppBar.
    final tiles = <DashboardCard>[
      DashboardCard(
        icon: Icons.add_road,
        title: 'Record Trip',
        subtitle: 'Record a new trip / sale',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NewTripScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.bar_chart,
        title: 'My Trip Summary',
        subtitle: 'Daily / weekly / monthly view',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DriverTripsSummaryScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.receipt_long,
        title: 'Record Expense',
        subtitle: 'Fuel, tyres, repairs, etc.',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NewExpenseScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.account_balance_wallet,
        title: 'Record Bank Deposit',
        subtitle: 'Record today’s banking',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NewBankingScreen()),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          walletCard,
          const SizedBox(height: 12),
          Expanded(
            child: DashboardGrid(tiles: tiles),
          ),
        ],
      ),
    );
  }
}
