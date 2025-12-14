import 'dart:async';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'package:mellan_tsms/services/fcm_service.dart';
import 'package:mellan_tsms/services/company_branding_service.dart';
import 'package:mellan_tsms/services/push_notifications_service.dart';
import 'package:mellan_tsms/services/sync_service.dart';

// ✅ Refactored dashboards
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

  bool _online = true;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  @override
  void initState() {
    super.initState();
    _loadUserContext();

    // FCM
    FcmService.instance.initForCurrentUser();

    // Connectivity + offline sync
    _initConnectivity();
    _connectivitySub =
        Connectivity().onConnectivityChanged.listen((results) async {
          final nowOnline =
              results.isNotEmpty && results.first != ConnectivityResult.none;
          if (mounted) setState(() => _online = nowOnline);

          if (nowOnline) {
            await SyncService.instance.syncAllPending();
          }
        });
  }

  Future<void> _initConnectivity() async {
    final result = await Connectivity().checkConnectivity();
    final nowOnline = result != ConnectivityResult.none;
    if (mounted) setState(() => _online = nowOnline);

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

    // With AuthGate this should rarely happen, but keep safe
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
      final doc =
      await FirebaseFirestore.instance.collection('users').doc(user.uid).get();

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
          margin = marginRaw is num
              ? marginRaw.toDouble()
              : double.tryParse('$marginRaw') ?? 0;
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
        final amount =
        (doc['amount'] is num) ? (doc['amount'] as num).toDouble() : 0.0;
        totalExpenses += amount;
      }

      // Banking
      final bankingSnap = await FirebaseFirestore.instance
          .collection('banking')
          .where('driverId', isEqualTo: driverId)
          .get();

      for (final doc in bankingSnap.docs) {
        final amount =
        (doc['amount'] is num) ? (doc['amount'] as num).toDouble() : 0.0;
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading wallet: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingWallet = false);
    }
  }

  Future<void> _logout() async {
    // ✅ No manual navigation; AuthGate will switch to Login automatically
    await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final role = (_role ?? 'driver').toLowerCase();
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
            title: Text(
              titleBuffer.toString(),
              style: const TextStyle(fontSize: 15),
            ),
            actions: [
              if (!_online)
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
          onPressed: _driverId == null || _loadingWallet
              ? null
              : () => _loadDriverWallet(_driverId!),
        ),
      ),
    );
  }
}
