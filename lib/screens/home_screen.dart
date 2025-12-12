import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mellan_tsms/services/fcm_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:mellan_tsms/services/company_branding_service.dart';

// Driver-facing screens
import 'new_trip_screen.dart';
import 'new_expense_screen.dart';
import 'new_banking_screen.dart';
import 'driver_trips_summary_screen.dart';

// Office/admin-facing screens
import 'settings_home_screen.dart';
import 'daily_summary_screen.dart';
import 'driver_statement_screen.dart';
import 'financial_summary_screen.dart';
import 'driver_wallet_overview_screen.dart';
import 'admin_dashboard_screen.dart';

import '../services/push_notifications_service.dart';
import '../services/sync_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  String? _role;
  String? _userName;
  String? _driverId;

  bool _loadingWallet = false;
  double? _driverWallet;

  bool _online = true;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    _loadUserContext();

    FcmService.instance.initForCurrentUser();

    _initConnectivity();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) async {
      final nowOnline = results.isNotEmpty && results.first != ConnectivityResult.none;
      setState(() => _online = nowOnline);

      if (nowOnline) {
        await SyncService.instance.syncAllPending();
      }
    });
  }

  Future<void> _initConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    final nowOnline = result != ConnectivityResult.none;
    setState(() => _online = nowOnline);

    if (nowOnline) {
      await SyncService.instance.syncAllPending();
    }
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    super.dispose();
  }

  Future<void> _loadUserContext() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _role = 'driver';
        _userName = null;
        _driverId = null;
        _loading = false;
      });
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();

      String role = 'driver';
      String? name = user.email;
      String? driverId;

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        role = (data['role'] ?? 'driver') as String;
        name = data['name'] as String? ?? name;
        driverId = data['driverId'] as String?;
      }

      setState(() {
        _role = role;
        _userName = name;
        _driverId = driverId;
        _loading = false;
      });

      if (role == 'driver' && driverId != null) {
        await _loadDriverWallet(driverId);
      }

      if (mounted) {
        PushNotificationsService.instance.init(context);
      }
    } catch (e) {
      debugPrint('Error loading user context: $e');
      setState(() {
        _role = 'driver';
        _userName = null;
        _driverId = null;
        _loading = false;
      });
    }
  }

  Future<void> _loadDriverWallet(String driverId) async {
    setState(() {
      _loadingWallet = true;
      _driverWallet = null;
    });

    double totalMargin = 0;
    double totalExpenses = 0;
    double totalBanking = 0;

    try {
      // Trips → margin
      final tripsSnap = await FirebaseFirestore.instance
          .collection('trips')
          .where('driverId', isEqualTo: driverId)
          .get();

      for (final doc in tripsSnap.docs) {
        final data = doc.data();
        double margin;
        if (data.containsKey('margin')) {
          final marginRaw = data['margin'];
          margin = marginRaw is num ? marginRaw.toDouble() : double.tryParse('$marginRaw') ?? 0;
        } else {
          final sales = (data['salesPrice'] is num) ? (data['salesPrice'] as num).toDouble() : 0.0;
          final cost = (data['costPrice'] is num) ? (data['costPrice'] as num).toDouble() : 0.0;
          margin = sales - cost;
        }
        totalMargin += margin;
      }

      // Expenses
      final expensesSnap = await FirebaseFirestore.instance
          .collection('expenses')
          .where('driverId', isEqualTo: driverId)
          .get();

      for (final doc in expensesSnap.docs) {
        final amount = (doc['amount'] is num) ? (doc['amount'] as num).toDouble() : 0.0;
        totalExpenses += amount;
      }

      // Banking
      final bankingSnap = await FirebaseFirestore.instance
          .collection('banking')
          .where('driverId', isEqualTo: driverId)
          .get();

      for (final doc in bankingSnap.docs) {
        final amount = (doc['amount'] is num) ? (doc['amount'] as num).toDouble() : 0.0;
        totalBanking += amount;
      }

      final expected = totalMargin - totalExpenses;
      final wallet = totalBanking - expected;

      if (mounted) {
        setState(() => _driverWallet = wallet);
      }
    } catch (e) {
      debugPrint('Error calculating driver wallet: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error loading wallet: $e')));
      }
    } finally {
      if (mounted) setState(() => _loadingWallet = false);
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final role = _role ?? 'driver';
    final isDriver = role == 'driver';

    return StreamBuilder<CompanyBranding?>(
      stream: CompanyBrandingService.instance.watchBranding(),
      builder: (context, snapshot) {
        final branding = snapshot.data;
        final companyName = branding?.name ?? 'Mellan TSMS';

        final titleBuffer = StringBuffer(companyName);
        titleBuffer.write(' - ${role.toUpperCase()}');
        if (_userName != null && _userName!.isNotEmpty) {
          titleBuffer.write(' | $_userName');
        }

        return Scaffold(
          appBar: AppBar(
            leading: branding?.iconUrl == null
                ? const Icon(Icons.local_shipping)
                : Padding(
              padding: const EdgeInsets.all(6.0),
              child: CircleAvatar(
                backgroundImage: NetworkImage(branding!.iconUrl!),
                backgroundColor: Colors.transparent,
              ),
            ),
            title: Text(titleBuffer.toString(), style: const TextStyle(fontSize: 15)),
            actions: [
              IconButton(
                tooltip: 'Logout',
                onPressed: _logout,
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          body: isDriver ? _buildDriverDashboard() : _buildOfficeDashboard(role),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // DRIVER DASHBOARD
  // ---------------------------------------------------------------------------

  Widget _buildDriverDashboard() {
    final tiles = <_DashboardCard>[
      _DashboardCard(
        icon: Icons.add_road,
        title: 'Record Trip',
        subtitle: 'Record a new trip / sale',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewTripScreen())),
      ),
      _DashboardCard(
        icon: Icons.bar_chart,
        title: 'My Trip Summary',
        subtitle: 'Daily / weekly / monthly view',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DriverTripsSummaryScreen())),
      ),
      _DashboardCard(
        icon: Icons.receipt_long,
        title: 'Record Expense',
        subtitle: 'Fuel, tyres, repairs, etc.',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewExpenseScreen())),
      ),
      _DashboardCard(
        icon: Icons.account_balance_wallet,
        title: 'Record Bank Deposit',
        subtitle: 'Record today\'s banking',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NewBankingScreen())),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildDriverWalletCard(),
          const SizedBox(height: 12),
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 4 / 3,
              children: tiles.map((t) => Card(
                elevation: 2,
                child: InkWell(
                  onTap: t.onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(t.icon, size: 28),
                        const SizedBox(height: 8),
                        Text(t.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Expanded(
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Text(t.subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriverWalletCard() {
    String text;
    Color color = Colors.black87;

    if (_loadingWallet) {
      text = 'Loading wallet...';
    } else if (_driverWallet == null) {
      text = 'My Wallet: KES 0.00';
    } else {
      final w = _driverWallet!;
      final sign = w >= 0 ? '' : '-';
      final absVal = w.abs().toStringAsFixed(2);
      text = 'My Wallet: KES $sign$absVal';
      color = w >= 0 ? Colors.green : Colors.red;
    }

    return Card(
      elevation: 2,
      child: ListTile(
        leading: const Icon(Icons.account_balance_wallet),
        title: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
        subtitle: const Text('Positive = over-bank / Negative = under-bank vs expected', style: TextStyle(fontSize: 11)),
        trailing: IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: _driverId == null || _loadingWallet ? null : () => _loadDriverWallet(_driverId!),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // OFFICE / ADMIN DASHBOARD
  // ---------------------------------------------------------------------------

  Widget _buildOfficeDashboard(String role) {
    final isAdmin = role == 'admin';

    final tiles = <_DashboardCard>[
      _DashboardCard(
        icon: Icons.analytics,
        title: 'Summary',
        subtitle: 'Daily / range overview',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DailySummaryScreen())),
      ),
      _DashboardCard(
        icon: Icons.receipt_long,
        title: 'Driver Statement',
        subtitle: 'Select a driver to view their wallet & transactions',
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const _DriverStatementSelectorScreen()),
        ),
      ),
      _DashboardCard(
        icon: Icons.account_balance,
        title: 'Financial Summary',
        subtitle: 'Period totals & variance',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FinancialSummaryScreen())),
      ),
      _DashboardCard(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Driver Wallets',
        subtitle: 'Live balances per driver',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DriverWalletOverviewScreen())),
      ),
      _DashboardCard(
        icon: Icons.settings,
        title: 'Settings',
        subtitle: 'Materials, categories, bank accounts, etc.',
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsHomeScreen())),
      ),
    ];

    if (isAdmin) {
      tiles.add(
        _DashboardCard(
          icon: Icons.dashboard_customize,
          title: 'Admin Dashboard',
          subtitle: 'Web-optimised overview',
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen())),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: GridView.count(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 4 / 3,
        children: tiles.map((t) => Card(
          elevation: 2,
          child: InkWell(
            onTap: t.onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(t.icon, size: 28),
                  const SizedBox(height: 8),
                  Text(t.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Expanded(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Text(t.subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        )).toList(),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// New screen to select a driver before viewing statement
// -----------------------------------------------------------------------------
class _DriverStatementSelectorScreen extends StatefulWidget {
  const _DriverStatementSelectorScreen();

  @override
  State<_DriverStatementSelectorScreen> createState() => __DriverStatementSelectorScreenState();
}

class __DriverStatementSelectorScreenState extends State<_DriverStatementSelectorScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Select Driver')),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('drivers').orderBy('fullName').snapshots(),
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
                  Navigator.pushReplacement(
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

// -----------------------------------------------------------------------------
// Helper model
// -----------------------------------------------------------------------------
class _DashboardCard {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  _DashboardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
}