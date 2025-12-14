import 'package:flutter/material.dart';
import 'auth_gate.dart';

class MellanApp extends StatelessWidget {
  const MellanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Mellan TSMS',
      theme: ThemeData(useMaterial3: true),
      home: const AuthGate(),
    );
  }
}
