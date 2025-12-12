import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class BankSettingsScreen extends StatefulWidget {
  const BankSettingsScreen({super.key});

  @override
  State<BankSettingsScreen> createState() => _BankSettingsScreenState();
}

class _BankSettingsScreenState extends State<BankSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final bankAccountsQuery =
    FirebaseFirestore.instance.collection('bank_accounts').orderBy('name');
    final paymentMethodsQuery =
    FirebaseFirestore.instance.collection('payment_methods').orderBy('name');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bank Accounts & Payment Methods'),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: bankAccountsQuery.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _errorWidget('Error loading bank accounts', snapshot.error);
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                var docs = snapshot.data?.docs ?? [];
                docs.sort((a, b) {
                  final ad = a.data() as Map<String, dynamic>;
                  final bd = b.data() as Map<String, dynamic>;
                  final aActive = (ad['isActive'] ?? true) as bool;
                  final bActive = (bd['isActive'] ?? true) as bool;
                  if (aActive != bActive) {
                    return bActive ? 1 : -1;
                  }
                  final aName = (ad['name'] ?? '') as String;
                  final bName = (bd['name'] ?? '') as String;
                  return aName.toLowerCase().compareTo(bName.toLowerCase());
                });

                return _buildSection(
                  title: 'Bank Accounts',
                  emptyHint:
                  'No bank accounts configured yet.\nTap the "+" button below to add one.',
                  docs: docs,
                  onAdd: _showBankAccountDialog,
                  onEdit: (doc) => _showBankAccountDialog(doc: doc),
                  onToggle: _toggleBankAccountActive,
                  onDelete: _deleteBankAccount,
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: paymentMethodsQuery.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _errorWidget('Error loading payment methods', snapshot.error);
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                var docs = snapshot.data?.docs ?? [];
                docs.sort((a, b) {
                  final ad = a.data() as Map<String, dynamic>;
                  final bd = b.data() as Map<String, dynamic>;
                  final aActive = (ad['isActive'] ?? true) as bool;
                  final bActive = (bd['isActive'] ?? true) as bool;
                  if (aActive != bActive) {
                    return bActive ? 1 : -1;
                  }
                  final aName = (ad['name'] ?? '') as String;
                  final bName = (bd['name'] ?? '') as String;
                  return aName.toLowerCase().compareTo(bName.toLowerCase());
                });

                return _buildSection(
                  title: 'Payment Methods',
                  emptyHint:
                  'No payment methods configured yet.\nTap the "+" button below to add one.',
                  docs: docs,
                  onAdd: _showPaymentMethodDialog,
                  onEdit: (doc) => _showPaymentMethodDialog(doc: doc),
                  onToggle: _togglePaymentMethodActive,
                  onDelete: _deletePaymentMethod,
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  Widget _errorWidget(String title, Object? error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          '$title:\n$error',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.red),
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required String emptyHint,
    required List<QueryDocumentSnapshot> docs,
    required VoidCallback onAdd,
    required void Function(DocumentSnapshot) onEdit,
    required Future<void> Function(DocumentSnapshot, bool) onToggle,
    required Future<void> Function(DocumentSnapshot) onDelete,
  }) {
    if (docs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style:
              const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              emptyHint,
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              IconButton(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                tooltip: 'Add',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              itemCount: docs.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final doc = docs[index];
                final data = doc.data() as Map<String, dynamic>;

                final name = (data['name'] ?? '') as String;
                final details = (data['details'] ?? '') as String;
                final isActive = (data['isActive'] ?? true) as bool;

                final titleText = name.isEmpty ? '(No name)' : name;
                final subtitleParts = <String>[];
                if (details.isNotEmpty) subtitleParts.add(details);
                subtitleParts.add(isActive ? 'Active' : 'Inactive');

                return ListTile(
                  title: Text(
                    titleText,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: isActive ? Colors.black : Colors.black54,
                    ),
                  ),
                  subtitle: Text(
                    subtitleParts.join(' • '),
                    style: TextStyle(
                      color: isActive ? Colors.black54 : Colors.black45,
                    ),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) {
                      if (value == 'edit') {
                        onEdit(doc);
                      } else if (value == 'toggle') {
                        onToggle(doc, !isActive);
                      } else if (value == 'delete') {
                        onDelete(doc);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(
                        value: 'edit',
                        child: Text('Edit'),
                      ),
                      PopupMenuItem(
                        value: 'toggle',
                        child: Text(isActive ? 'Deactivate' : 'Activate'),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Delete permanently'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFab(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton.extended(
          heroTag: 'fab_bank',
          onPressed: _showBankAccountDialog,
          icon: const Icon(Icons.account_balance),
          label: const Text('Add Bank A/C'),
        ),
        const SizedBox(height: 12),
        FloatingActionButton.extended(
          heroTag: 'fab_payment',
          onPressed: _showPaymentMethodDialog,
          icon: const Icon(Icons.payment),
          label: const Text('Add Payment Method'),
        ),
      ],
    );
  }

  Future<void> _toggleBankAccountActive(
      DocumentSnapshot doc, bool newValue) async {
    try {
      await doc.reference.update({'isActive': newValue});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating bank account: $e')),
      );
    }
  }

  Future<void> _deleteBankAccount(DocumentSnapshot doc) async {
    final confirm = await _confirmDelete(
      'Delete bank account',
      'Are you sure you want to permanently delete this bank account?',
    );
    if (!confirm) return;
    try {
      await doc.reference.delete();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting bank account: $e')),
      );
    }
  }

  Future<void> _togglePaymentMethodActive(
      DocumentSnapshot doc, bool newValue) async {
    try {
      await doc.reference.update({'isActive': newValue});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating payment method: $e')),
      );
    }
  }

  Future<void> _deletePaymentMethod(DocumentSnapshot doc) async {
    final confirm = await _confirmDelete(
      'Delete payment method',
      'Are you sure you want to permanently delete this payment method?',
    );
    if (!confirm) return;
    try {
      await doc.reference.delete();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting payment method: $e')),
      );
    }
  }

  Future<bool> _confirmDelete(String title, String message) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    ) ??
        false;
    return confirm;
  }

  Future<void> _showBankAccountDialog({DocumentSnapshot? doc}) async {
    final isEditing = doc != null;
    String initialName = '';
    String initialDetails = '';
    bool initialActive = true;

    if (isEditing) {
      final data = doc.data() as Map<String, dynamic>;
      initialName = (data['name'] ?? '') as String;
      initialDetails = (data['details'] ?? '') as String;
      initialActive = (data['isActive'] ?? true) as bool;
    }

    final nameController = TextEditingController(text: initialName);
    final detailsController = TextEditingController(text: initialDetails);
    bool isActive = initialActive;
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isEditing ? 'Edit Bank Account' : 'Add Bank Account'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'e.g. NCBA KES A/C',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter account name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: detailsController,
                    decoration: const InputDecoration(
                      labelText: 'Details (optional)',
                      hintText: 'e.g. Account number or branch',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: isActive,
                    onChanged: (val) {
                      isActive = val;
                      (context as Element).markNeedsBuild();
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final name = nameController.text.trim();
                final details = detailsController.text.trim();

                try {
                  if (isEditing) {
                    await doc.reference.update({
                      'name': name,
                      'details': details,
                      'isActive': isActive,
                    });
                  } else {
                    await FirebaseFirestore.instance
                        .collection('bank_accounts')
                        .add({
                      'name': name,
                      'details': details,
                      'isActive': isActive,
                      'createdAt': FieldValue.serverTimestamp(),
                    });
                  }
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error saving bank account: $e')),
                  );
                }
              },
              child: Text(isEditing ? 'Save' : 'Add'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showPaymentMethodDialog({DocumentSnapshot? doc}) async {
    final isEditing = doc != null;
    String initialName = '';
    String initialDetails = '';
    bool initialActive = true;

    if (isEditing) {
      final data = doc.data() as Map<String, dynamic>;
      initialName = (data['name'] ?? '') as String;
      initialDetails = (data['details'] ?? '') as String;
      initialActive = (data['isActive'] ?? true) as bool;
    }

    final nameController = TextEditingController(text: initialName);
    final detailsController = TextEditingController(text: initialDetails);
    bool isActive = initialActive;
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isEditing ? 'Edit Payment Method' : 'Add Payment Method'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'e.g. M-Pesa, Cash deposit, Cheque',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter method name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: detailsController,
                    decoration: const InputDecoration(
                      labelText: 'Details (optional)',
                      hintText: 'e.g. Notes about usage',
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Active'),
                    value: isActive,
                    onChanged: (val) {
                      isActive = val;
                      (context as Element).markNeedsBuild();
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;

                final name = nameController.text.trim();
                final details = detailsController.text.trim();

                try {
                  if (isEditing) {
                    await doc.reference.update({
                      'name': name,
                      'details': details,
                      'isActive': isActive,
                    });
                  } else {
                    await FirebaseFirestore.instance
                        .collection('payment_methods')
                        .add({
                      'name': name,
                      'details': details,
                      'isActive': isActive,
                      'createdAt': FieldValue.serverTimestamp(),
                    });
                  }
                  if (context.mounted) {
                    Navigator.of(context).pop();
                  }
                } catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Error saving payment method: $e')),
                  );
                }
              },
              child: Text(isEditing ? 'Save' : 'Add'),
            ),
          ],
        );
      },
    );
  }
}
