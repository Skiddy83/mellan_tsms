import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'materials_settings_screen.dart';
import 'package:mellan_tsms/legacy/screens/expense_categories_settings_screen.dart';
import 'package:mellan_tsms/legacy/screens/bank_settings_screen.dart';
import 'package:mellan_tsms/legacy/screens/company_info_screen.dart';


class SettingsHomeScreen extends StatefulWidget {
  const SettingsHomeScreen({super.key});

  @override
  State<SettingsHomeScreen> createState() => _SettingsHomeScreenState();
}

class _SettingsHomeScreenState extends State<SettingsHomeScreen> {
  bool _loading = true;
  String? _role;
  String? _userName;

  @override
  void initState() {
    super.initState();
    _loadUserContext();
  }

  Future<void> _loadUserContext() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() {
        _role = 'driver';
        _loading = false;
      });
      return;
    }

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      String role = 'driver';
      String? name;

      if (userDoc.exists) {
        final data = userDoc.data() as Map<String, dynamic>;
        role = (data['role'] ?? 'driver') as String;
        name = data['name'] as String? ?? user.email;
      }

      setState(() {
        _role = role;
        _userName = name;
        _loading = false;
      });
    } catch (e) {
      debugPrint('Error loading user context in SettingsHomeScreen: $e');
      setState(() {
        _role = 'driver';
        _userName = null;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final role = _role ?? 'driver';
    final isOfficeOrAdmin = role == 'office' || role == 'admin';

    if (!isOfficeOrAdmin) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Settings'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Settings are only available for office and admin users.\n\n'
                  'You are logged in as: ${role.toUpperCase()}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings${_userName != null ? ' - $_userName (${role.toUpperCase()})' : ''}',
          style: const TextStyle(fontSize: 16),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Configuration',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),

          // Company Information & Branding Card (with your logo)
          Card(
            child: ListTile(
              leading: Image.asset(
                'assets/branding/mellan_icon.png',
                width: 32,
                height: 32,
              ),
              title: const Text('Company Information & Branding'),
              subtitle: const Text('Name, contacts, logo & icon'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const CompanyInfoScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Goods / Materials
          Card(
            child: ListTile(
              leading: const Icon(Icons.category),
              title: const Text('Goods / Materials'),
              subtitle: const Text(
                  'Configure materials like sand, ballast, murram, hardcore, etc.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const MaterialsSettingsScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Expense Categories
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long),
              title: const Text('Expense Categories'),
              subtitle:
              const Text('Manage expense types used in the Expenses module.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                    const ExpenseCategoriesSettingsScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Bank Settings
          Card(
            child: ListTile(
              leading: const Icon(Icons.account_balance),
              title: const Text('Bank Accounts & Payment Methods'),
              subtitle: const Text(
                  'Configure where money is banked and payment methods for deposits.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const BankSettingsScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          // Numbering placeholder
          Card(
            child: ListTile(
              leading: const Icon(Icons.confirmation_number),
              title: const Text('Numbering & Prefixes'),
              subtitle: const Text(
                  'COMING SOON: Invoice and delivery note prefixes and formats.'),
              enabled: false,
            ),
          ),
        ],
      ),
    );
  }
}
