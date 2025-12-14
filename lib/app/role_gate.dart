import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:mellan_tsms/legacy/screens/home_screen.dart';

class RoleGate extends StatelessWidget {
  const RoleGate({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    // Safety fallback (normally AuthGate prevents this)
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Not signed in')),
      );
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // If user doc missing/unreadable → safe default
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const HomeScreen();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>;
        final role = (data['role'] as String?)?.toLowerCase() ?? 'driver';

        // ✅ Your HomeScreen already shows driver tiles vs office tiles based on role
        // driver -> _buildDriverDashboard()
        // office/admin/accountant -> _buildOfficeDashboard(role)
        return const HomeScreen();
      },
    );
  }
}
