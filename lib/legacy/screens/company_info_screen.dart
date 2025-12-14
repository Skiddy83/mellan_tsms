import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class CompanyInfoScreen extends StatefulWidget {
  const CompanyInfoScreen({super.key});

  @override
  State<CompanyInfoScreen> createState() => _CompanyInfoScreenState();
}

class _CompanyInfoScreenState extends State<CompanyInfoScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _websiteController = TextEditingController();

  String? _logoUrl;
  String? _iconUrl;

  bool _loading = true;
  bool _saving = false;
  bool _uploadingLogo = false;
  bool _uploadingIcon = false;

  @override
  void initState() {
    super.initState();
    _loadCompanyInfo();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _websiteController.dispose();
    super.dispose();
  }

  Future<void> _loadCompanyInfo() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('settings')
          .doc('company')
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        _nameController.text = data['name'] as String? ?? '';
        _addressController.text = data['address'] as String? ?? '';
        _phoneController.text = data['phone'] as String? ?? '';
        _emailController.text = data['email'] as String? ?? '';
        _websiteController.text = data['website'] as String? ?? '';
        _logoUrl = data['logoUrl'] as String?;
        _iconUrl = data['iconUrl'] as String?;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading company info: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _saveCompanyInfo() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await FirebaseFirestore.instance
          .collection('settings')
          .doc('company')
          .set({
        'name': _nameController.text.trim(),
        'address': _addressController.text.trim(),
        'phone': _phoneController.text.trim(),
        'email': _emailController.text.trim(),
        'website': _websiteController.text.trim(),
        'logoUrl': _logoUrl,
        'iconUrl': _iconUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Company information saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving company info: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Save URLs to Firestore immediately after upload (so preview works even after refresh)
  Future<void> _saveBrandingUrls() async {
    await FirebaseFirestore.instance
        .collection('settings')
        .doc('company')
        .set({
      'logoUrl': _logoUrl,
      'iconUrl': _iconUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _pickAndUploadLogo() async {
    await _pickAndUploadImage(
      storagePath: 'company/logo.png',
      onUploadingFlag: (v) => _uploadingLogo = v,
      onUrlSaved: (url) => _logoUrl = url,
    );
  }

  Future<void> _pickAndUploadIcon() async {
    await _pickAndUploadImage(
      storagePath: 'company/icon.png',
      onUploadingFlag: (v) => _uploadingIcon = v,
      onUrlSaved: (url) => _iconUrl = url,
    );
  }

  Future<void> _pickAndUploadImage({
    required String storagePath,
    required void Function(bool) onUploadingFlag,
    required void Function(String) onUrlSaved,
  }) async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (picked == null) return;

      Uint8List bytes = await picked.readAsBytes();

      setState(() => onUploadingFlag(true));

      final ref = FirebaseStorage.instance.ref().child(storagePath);
      final task = ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/png'),
      );

      await task.whenComplete(() {});

      final url = await ref.getDownloadURL();

      setState(() {
        onUrlSaved(url);
        onUploadingFlag(false);
      });

      await _saveBrandingUrls(); // Save URL to Firestore immediately

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image uploaded successfully')),
        );
      }

      // Small delay to give Firebase time to make the image available
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) setState(() {}); // Force rebuild preview
    } catch (e) {
      setState(() => onUploadingFlag(false));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error uploading image: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Company Information'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Company Details',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Company Name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _websiteController,
                decoration: const InputDecoration(
                  labelText: 'Website',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 12),
              const Text(
                'Branding',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              _buildLogoRow(),
              const SizedBox(height: 16),
              _buildIconRow(),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _saving ? null : _saveCompanyInfo,
                  icon: _saving
                      ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.save),
                  label: Text(_saving ? 'Saving...' : 'Save'),
                ),
              ),
              const SizedBox(height: 12),
              if (kIsWeb)
                const Text(
                  'Note: Image picking uses the browser\'s file picker on web.',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Company Logo (wide)'),
              const SizedBox(height: 4),
              _buildImagePreview(_logoUrl, placeholderText: 'No logo set'),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          children: [
            ElevatedButton.icon(
              onPressed: _uploadingLogo ? null : _pickAndUploadLogo,
              icon: _uploadingLogo
                  ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Icon(Icons.upload),
              label: Text(_uploadingLogo ? 'Uploading...' : 'Upload Logo'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildIconRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('App Icon / Round Logo'),
              const SizedBox(height: 4),
              _buildImagePreview(_iconUrl, placeholderText: 'No icon set'),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          children: [
            ElevatedButton.icon(
              onPressed: _uploadingIcon ? null : _pickAndUploadIcon,
              icon: _uploadingIcon
                  ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
                  : const Icon(Icons.upload),
              label: Text(_uploadingIcon ? 'Uploading...' : 'Upload Icon'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildImagePreview(String? url, {required String placeholderText}) {
    const double size = 80;

    if (url == null || url.isEmpty) {
      return Container(
        width: size * 2,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey.shade200,
          border: Border.all(color: Colors.black12),
        ),
        alignment: Alignment.center,
        child: Text(
          placeholderText,
          style: const TextStyle(fontSize: 11, color: Colors.black54),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        width: size * 2,
        height: size,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return const Center(child: CircularProgressIndicator(strokeWidth: 2));
        },
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: size * 2,
            height: size,
            color: Colors.grey.shade200,
            alignment: Alignment.center,
            child: const Text(
              'Still loading...',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
          );
        },
      ),
    );
  }
}