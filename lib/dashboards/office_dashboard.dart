import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../widgets/dashboard_card.dart';

// Screens
import '../legacy/screens/daily_summary_screen.dart';
import '../legacy/screens/driver_statement_screen.dart';
import '../legacy/screens/financial_summary_screen.dart';
import '../legacy/screens/settings_home_screen.dart';
import '../legacy/screens/vehicle_management_screen.dart';
import '../legacy/screens/vehicle_compliance_screen.dart';
import '../legacy/screens/driver_wallet_overview_screen.dart';
import '../legacy/screens/admin_dashboard_screen.dart';
import '../legacy/screens/admin_console_screen.dart';


class OfficeDashboard extends StatelessWidget {
  final String role;

  const OfficeDashboard({super.key, required this.role});

  @override
  Widget build(BuildContext context) {
    final isAdmin = role.toLowerCase() == 'admin';

    final tiles = <DashboardCard>[
      DashboardCard(
        icon: Icons.analytics,
        title: 'Summary',
        subtitle: 'Daily / range overview',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DailySummaryScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.receipt_long,
        title: 'Driver Statement',
        subtitle: 'Select a driver to view wallet & transactions',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DriverStatementSelectorScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.local_shipping,
        title: 'Vehicles',
        subtitle: 'Manage vehicles & assignments',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => VehicleManagementScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.check_circle,
        title: 'Compliance & Alerts',
        subtitle: 'Track insurance & roadworthy expiry',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => VehicleComplianceScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.account_balance,
        title: 'Financial Summary',
        subtitle: 'Period totals & variance',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FinancialSummaryScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Driver Wallets',
        subtitle: 'Live balances per driver',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DriverWalletOverviewScreen()),
        ),
      ),
      DashboardCard(
        icon: Icons.settings,
        title: 'Settings',
        subtitle: 'Materials, categories, banks, etc.',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const SettingsHomeScreen()),
        ),
      ),
    ];

    // ✅ Admin-only: pure administration + optional web dashboard
    if (isAdmin) {
      tiles.addAll([
        DashboardCard(
          icon: Icons.admin_panel_settings,
          title: 'Admin Console',
          subtitle: 'Users, roles, master data, audit',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminConsoleScreen()),
          ),
        ),
        DashboardCard(
          icon: Icons.dashboard_customize,
          title: 'Admin Dashboard',
          subtitle: 'Web-optimised overview',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AdminDashboardScreen()),
          ),
        ),
      ]);
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: DashboardGrid(tiles: tiles),
    );
  }
}

// -----------------------------------------------------------------------------
// Driver Statement Selector (moved out of HomeScreen)
// -----------------------------------------------------------------------------
class DriverStatementSelectorScreen extends StatelessWidget {
  const DriverStatementSelectorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Select Driver')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('drivers')
            .orderBy('fullName')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No drivers found'));
          }

          final drivers = snapshot.data!.docs;

          return ListView.builder(
            itemCount: drivers.length,
            itemBuilder: (context, index) {
              final driver = drivers[index];
              final name = driver['fullName'] as String? ?? 'Unknown Driver';
              final id = driver.id;

              return ListTile(
                leading: const Icon(Icons.person),
                title: Text(name),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DriverStatementScreen(
                        driverId: id,
                        driverName: name,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
