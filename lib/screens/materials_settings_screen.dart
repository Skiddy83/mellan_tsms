import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class MaterialsSettingsScreen extends StatefulWidget {
  const MaterialsSettingsScreen({super.key});

  @override
  State<MaterialsSettingsScreen> createState() => _MaterialsSettingsScreenState();
}

class _MaterialsSettingsScreenState extends State<MaterialsSettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final materialsQuery = FirebaseFirestore.instance
        .collection('materials')
        .orderBy('name');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Goods / Materials'),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: materialsQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Error loading materials:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          var docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No materials configured yet.\n\n'
                      'Tap the "+" button to add your first material, e.g. "Clean River Sand".',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14),
                ),
              ),
            );
          }

          // Sort: active first, then by name
          docs.sort((a, b) {
            final ad = a.data() as Map<String, dynamic>;
            final bd = b.data() as Map<String, dynamic>;
            final aActive = (ad['isActive'] ?? true) as bool;
            final bActive = (bd['isActive'] ?? true) as bool;
            if (aActive != bActive) {
              // active (true) first
              return bActive ? 1 : -1;
            }
            final aName = (ad['name'] ?? '') as String;
            final bName = (bd['name'] ?? '') as String;
            return aName.toLowerCase().compareTo(bName.toLowerCase());
          });

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;

              final name = (data['name'] ?? '') as String;
              final code = (data['code'] ?? '') as String;
              final isActive = (data['isActive'] ?? true) as bool;

              final title = name.isEmpty ? '(No name)' : name;
              final subtitleParts = <String>[];
              if (code.isNotEmpty) {
                subtitleParts.add('Code: $code');
              }
              subtitleParts.add(isActive ? 'Active' : 'Inactive');

              return ListTile(
                title: Text(
                  title,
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
                      _showMaterialDialog(doc: doc);
                    } else if (value == 'toggle') {
                      _toggleMaterialActive(doc, !isActive);
                    } else if (value == 'delete') {
                      _deleteMaterial(doc);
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
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showMaterialDialog(),
        icon: const Icon(Icons.add),
        label: const Text('Add Material'),
      ),
    );
  }

  Future<void> _toggleMaterialActive(DocumentSnapshot doc, bool newValue) async {
    try {
      await doc.reference.update({'isActive': newValue});
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error updating material status: $e')),
      );
    }
  }

  Future<void> _deleteMaterial(DocumentSnapshot doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete material'),
          content: const Text(
            'Are you sure you want to permanently delete this material?\n\n'
                'If it is referenced by existing trips, you may prefer to deactivate instead.',
          ),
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

    if (!confirm) return;

    try {
      await doc.reference.delete();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting material: $e')),
      );
    }
  }

  Future<void> _showMaterialDialog({DocumentSnapshot? doc}) async {
    final isEditing = doc != null;
    String initialName = '';
    String initialCode = '';
    bool initialActive = true;

    if (isEditing) {
      final data = doc.data() as Map<String, dynamic>;
      initialName = (data['name'] ?? '') as String;
      initialCode = (data['code'] ?? '') as String;
      initialActive = (data['isActive'] ?? true) as bool;
    }

    final nameController = TextEditingController(text: initialName);
    final codeController = TextEditingController(text: initialCode);
    bool isActive = initialActive;
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(isEditing ? 'Edit Material' : 'Add Material'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Material Name',
                      hintText: 'e.g. Clean River Sand',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter material name';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: codeController,
                    decoration: const InputDecoration(
                      labelText: 'Code (optional)',
                      hintText: 'e.g. SAND-CR',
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
                final code = codeController.text.trim();

                try {
                  if (isEditing) {
                    await doc.reference.update({
                      'name': name,
                      'code': code,
                      'isActive': isActive,
                    });
                  } else {
                    await FirebaseFirestore.instance
                        .collection('materials')
                        .add({
                      'name': name,
                      'code': code,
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
                    SnackBar(content: Text('Error saving material: $e')),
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
