import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'package:mellan_tsms/services/company_branding_service.dart';
import 'package:mellan_tsms/app/app_init_gate.dart';
import 'package:mellan_tsms/widgets/app_brand.dart';

// Refactored dashboards
import '../../dashboards/driver_dashboard.dart';
import '../../dashboards/office_dashboard.dart';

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

  bool online = true; // Tracks connectivity status
  late StreamSubscription<List<ConnectivityResult>> _connectivitySub;

  @override
  void initState() {
    super.initState();
    _loadUserContext();
    _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    // Initial check
    final List<ConnectivityResult> results = await Connectivity().checkConnectivity();
    final bool nowOnline = !results.contains(ConnectivityResult.none);

    if (mounted) {
      setState(() => online = nowOnline);
    }

    // Listen for changes
    _connectivitySub = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      final bool nowOnline = !results.contains(ConnectivityResult.none);

      if (mounted) {
        setState(() => online = nowOnline);
      }

      // Optional: trigger sync when coming back online
      if (nowOnline) {
        // Your offline-to-online sync logic here
      }
    });
  }

  @override
  void dispose() {
    _connectivitySub.cancel();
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
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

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

    double totalMargin = 0.0;
    double totalExpenses = 0.0;
    double totalBanking = 0.0;

    try {
      // Margin from trips
      final tripsSnap = await FirebaseFirestore.instance
          .collection('trips')
          .where('driverId', isEqualTo: driverId)
          .get();

      for (final doc in tripsSnap.docs) {
        final data = doc.data();
        double margin = 0.0;

        if (data.containsKey('margin')) {
          final marginRaw = data['margin'];
          margin = marginRaw is num
              ? marginRaw.toDouble()
              : double.tryParse('$marginRaw') ?? 0.0;
        } else {
          final sales = (data['salesPrice'] is num)
              ? (data['salesPrice'] as num).toDouble()
              : 0.0;
          final cost = (data['costPrice'] is num)
              ? (data['costPrice'] as num).toDouble()
              : 0.0;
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
        final amount = (doc['amount'] is num)
            ? (doc['amount'] as num).toDouble()
            : 0.0;
        totalExpenses += amount;
      }

      // Banking
      final bankingSnap = await FirebaseFirestore.instance
          .collection('banking')
          .where('driverId', isEqualTo: driverId)
          .get();

      for (final doc in bankingSnap.docs) {
        final amount = (doc['amount'] is num)
            ? (doc['amount'] as num).toDouble()
            : 0.0;
        totalBanking += amount;
      }

      final double expected = totalMargin - totalExpenses;
      final double wallet = totalBanking - expected;

      if (mounted) {
        setState(() => _driverWallet = wallet);
      }
    } catch (e) {
      debugPrint('Error calculating driver wallet: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading wallet: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loadingWallet = false);
      }
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
  }

  Widget _buildDriverWalletCard() {
    String text;
    Color color = Colors.black87;

    if (_loadingWallet) {
      text = 'Loading wallet...';
    } else if (_driverWallet == null) {
      text = 'My Wallet: KES 0.00';
    } else {
      final double w = _driverWallet!;
      final String sign = w >= 0 ? '' : '-';
      final String absVal = w.abs().toStringAsFixed(2);
      text = 'My Wallet: KES $sign$absVal';
      color = w >= 0 ? Colors.green : Colors.red;
    }

    return Card(
      elevation: 2,
      child: ListTile(
        leading: const Icon(Icons.account_balance_wallet),
        title: Text(
          text,
          style: TextStyle(fontWeight: FontWeight.bold, color: color),
        ),
        subtitle: const Text(
          'Positive = over-bank / Negative = under-bank vs expected',
          style: TextStyle(fontSize: 11),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: (_driverId == null || _loadingWallet)
              ? null
              : () => _loadDriverWallet(_driverId!),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Use the AppOnlineScope value (it should reflect the same as our 'online' flag)
    final bool isOnline = AppOnlineScope.of(context).isOnline;

    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final String role = (_role ?? 'driver').toLowerCase();
    final bool isDriver = role == 'driver';

    return StreamBuilder<CompanyBranding?>(
      stream: CompanyBrandingService.instance.watchBranding(),
      builder: (context, snapshot) {
        final branding = snapshot.data;
        final String companyName = branding?.name ?? 'Mellan TSMS';

        final titleBuffer = StringBuffer(companyName);
        titleBuffer.write(' - ${role.toUpperCase()}');
        if (_userName != null && _userName!.isNotEmpty) {
          titleBuffer.write(' | $_userName');
        }

        return Scaffold(
          appBar: AppBar(
            leading: Padding(
              padding: const EdgeInsets.all(6.0),
              child: AppBrand.avatar(
                companyIconUrl: branding?.iconUrl,
                radius: 18,
              ),
            ),
            title: Text(
              titleBuffer.toString(),
              style: const TextStyle(fontSize: 15),
            ),
            actions: [
              if (!isOnline)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(Icons.cloud_off, size: 20),
                ),
              IconButton(
                tooltip: 'Logout',
                onPressed: _logout,
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          body: isDriver
              ? DriverDashboard(walletCard: _buildDriverWalletCard())
              : OfficeDashboard(role: role),
        );
      },
    );
  }
}