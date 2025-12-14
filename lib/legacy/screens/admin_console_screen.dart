import 'package:flutter/material.dart';

class AdminConsoleScreen extends StatelessWidget {
  const AdminConsoleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Console')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _item(context, 'User Management', Icons.people, () {
            // TODO: Navigate to user management screen
          }),
          _item(context, 'Roles & Permissions', Icons.security, () {}),
          _item(context, 'Master Data', Icons.storage, () {}),
          _item(context, 'Audit Logs', Icons.receipt_long, () {}),
          _item(context, 'System Health', Icons.monitor_heart, () {}),
        ],
      ),
    );
  }

  Widget _item(
      BuildContext context,
      String title,
      IconData icon,
      VoidCallback onTap,
      ) {
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
