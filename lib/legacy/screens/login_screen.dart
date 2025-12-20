import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:mellan_tsms/widgets/app_brand.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();

  // NOTE: We still use email for Firebase Auth (commercial-safe).
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _rememberMe = true;
  bool _isLoading = false;

  bool _isLoginMode = true; // Login vs Register
  String? _selectedRole; // For registration only

  late final AnimationController _spinCtrl;

  @override
  void initState() {
    super.initState();
    _spinCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat();
  }

  @override
  void dispose() {
    _spinCtrl.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _setWebPersistence() async {
    // Mobile persists by default. Web can be LOCAL or SESSION.
    if (!kIsWeb) return;

    if (_rememberMe) {
      await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
    } else {
      await FirebaseAuth.instance.setPersistence(Persistence.SESSION);
    }
  }

  Future<void> _submit() async {
    if (_formKey.currentState?.validate() != true) return;

    setState(() => _isLoading = true);

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    try {
      await _setWebPersistence();

      if (_isLoginMode) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        if (_selectedRole == null || _selectedRole!.isEmpty) {
          throw Exception('Please select a role');
        }

        final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );

        final uid = cred.user!.uid;
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'uid': uid,
          'email': email,
          'role': _selectedRole,
          'createdAt': FieldValue.serverTimestamp(),
          'driverId': null,
          'vehicleId': null,
          'fcmTokens': [],
          'displayName': '',
        }, SetOptions(merge: true));
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isLoginMode ? 'Login successful' : 'Account created successfully'),
          duration: const Duration(seconds: 2),
        ),
      );

      // IMPORTANT: Do not navigate here if you use AuthGate/RoleGate.
      // AuthGate will switch screens automatically after auth state updates.
      await Future.delayed(const Duration(milliseconds: 900));
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyAuthError(e))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
        return 'No account found for that email.';
      case 'wrong-password':
        return 'Wrong password.';
      case 'invalid-email':
        return 'Please enter a valid email.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Try again later.';
      case 'email-already-in-use':
        return 'An account already exists for that email.';
      case 'weak-password':
        return 'Password is too weak (minimum 6 characters).';
      default:
        return 'Authentication error: ${e.message ?? e.code}';
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter your email first, then tap “Forgot password?”')),
      );
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password reset email sent. Check your inbox/spam.')),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_friendlyAuthError(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appName = 'Mellan TSMS';
    final titleText = _isLoginMode ? 'Sign In' : 'Create Account';

    return Scaffold(
      appBar: AppBar(
        title: Text(appName),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // ✅ Always show official trademark logo on login
                          AppBrand.loginHeaderLogo(height: 56),
                          const SizedBox(height: 10),
                          Text(
                            appName,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),

                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              titleText,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Email
                          TextFormField(
                            controller: _emailController,
                            decoration: const InputDecoration(
                              labelText: 'Email',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.person),
                            ),
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              final v = value?.trim() ?? '';
                              if (v.isEmpty) return 'Email is required';
                              if (!v.contains('@')) return 'Enter a valid email';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),

                          // Password
                          TextFormField(
                            controller: _passwordController,
                            decoration: const InputDecoration(
                              labelText: 'Password',
                              border: OutlineInputBorder(),
                              prefixIcon: Icon(Icons.lock),
                            ),
                            obscureText: true,
                            validator: (value) {
                              final v = value ?? '';
                              if (v.isEmpty) return 'Password is required';
                              if (v.length < 6) return 'Minimum 6 characters';
                              return null;
                            },
                          ),

                          const SizedBox(height: 8),

                          Row(
                            children: [
                              Checkbox(
                                value: _rememberMe,
                                onChanged: (v) => setState(() => _rememberMe = v ?? true),
                              ),
                              const Text('Remember me'),
                              const Spacer(),
                              TextButton(
                                onPressed: _isLoading ? null : _forgotPassword,
                                child: const Text('Forgot password?'),
                              ),
                            ],
                          ),

                          // Role selector only when registering
                          if (!_isLoginMode) ...[
                            const SizedBox(height: 6),
                            DropdownButtonFormField<String>(
                              decoration: const InputDecoration(
                                labelText: 'Role',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.badge),
                              ),
                              items: const [
                                DropdownMenuItem(value: 'driver', child: Text('Driver')),
                                DropdownMenuItem(value: 'office', child: Text('Office')),
                                DropdownMenuItem(value: 'admin', child: Text('Admin')),
                              ],
                              initialValue: _selectedRole,
                              onChanged: (value) => setState(() => _selectedRole = value),
                              validator: (value) {
                                if (!_isLoginMode && (value == null || value.isEmpty)) {
                                  return 'Select a role';
                                }
                                return null;
                              },
                            ),
                          ],

                          const SizedBox(height: 14),

                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _isLoading ? null : _submit,
                              icon: _isLoading
                                  ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                                  : const Icon(Icons.login),
                              label: Text(_isLoginMode ? 'Login' : 'Create Account'),
                            ),
                          ),

                          const SizedBox(height: 10),

                          TextButton(
                            onPressed: _isLoading
                                ? null
                                : () => setState(() {
                              _isLoginMode = !_isLoginMode;
                            }),
                            child: Text(
                              _isLoginMode ? 'Create a new account' : 'I already have an account',
                            ),
                          ),

                          const SizedBox(height: 6),
                          const Text(
                            'Tip: Use email login for secure, commercial-ready access control.',
                            style: TextStyle(fontSize: 11, color: Colors.black54),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Loading overlay with rotating trademark mark
          if (_isLoading)
            _LoadingOverlay(
              controller: _spinCtrl,
            ),
        ],
      ),
    );
  }
}

class _LoadingOverlay extends StatelessWidget {
  final AnimationController controller;

  const _LoadingOverlay({
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withOpacity(0.20),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: controller,
              builder: (context, child) {
                final angle = controller.value * 2 * math.pi;
                return Transform.rotate(angle: angle, child: child);
              },
              child: CircleAvatar(
                radius: 34,
                backgroundColor: Colors.white,
                backgroundImage: const AssetImage('assets/branding/app_mark.png'),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Signing in...',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
