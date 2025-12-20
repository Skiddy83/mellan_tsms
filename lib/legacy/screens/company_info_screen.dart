import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:mellan_tsms/services/company_branding_service.dart';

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
    _loadOnce();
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

  Future<void> _loadOnce() async {
    setState(() => _loading = true);
    try {
      final branding = await CompanyBrandingService.instance.loadBrandingOnce();
      if (branding != null) {
        _nameController.text = branding.name;
        _addressController.text = branding.address ?? '';
        _phoneController.text = branding.phone ?? '';
        _emailController.text = branding.email ?? '';
        _websiteController.text = branding.website ?? '';
        _logoUrl = branding.logoUrl;
        _iconUrl = branding.iconUrl;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading company info: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveCompanyInfo() async {
    if (_formKey.currentState?.validate() != true) return;

    setState(() => _saving = true);
    try {
      await CompanyBrandingService.instance.saveCompanyInfo(
        name: _nameController.text.trim(),
        address: _addressController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        website: _websiteController.text.trim(),
        logoUrl: _logoUrl,
        iconUrl: _iconUrl,
      );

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

  Future<void> _uploadLogo() async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1400,
        maxHeight: 1400,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _uploadingLogo = true);

      // ✅ Returns HTTPS download URL
      final httpsUrl = await CompanyBrandingService.instance.uploadLogo(picked);

      setState(() {
        _logoUrl = httpsUrl;
        _uploadingLogo = false;
      });

      // ✅ Save URLs immediately so it persists after refresh
      await CompanyBrandingService.instance.saveCompanyInfo(
        name: _nameController.text.trim().isEmpty ? 'Mellan TSMS' : _nameController.text.trim(),
        address: _addressController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        website: _websiteController.text.trim(),
        logoUrl: _logoUrl,
        iconUrl: _iconUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logo uploaded')),
        );
      }
    } catch (e) {
      setState(() => _uploadingLogo = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error uploading logo: $e')),
        );
      }
    }
  }

  Future<void> _uploadIcon() async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;

      setState(() => _uploadingIcon = true);

      // ✅ Returns HTTPS download URL
      final httpsUrl = await CompanyBrandingService.instance.uploadIcon(picked);

      setState(() {
        _iconUrl = httpsUrl;
        _uploadingIcon = false;
      });

      // ✅ Save URLs immediately so it persists after refresh
      await CompanyBrandingService.instance.saveCompanyInfo(
        name: _nameController.text.trim().isEmpty ? 'Mellan TSMS' : _nameController.text.trim(),
        address: _addressController.text.trim(),
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        website: _websiteController.text.trim(),
        logoUrl: _logoUrl,
        iconUrl: _iconUrl,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Icon uploaded')),
        );
      }
    } catch (e) {
      setState(() => _uploadingIcon = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error uploading icon: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Company Information')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Company Details',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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

              const Text('Branding',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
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
                  'Note: Image picking uses the browser file picker on web.',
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
              _preview(_logoUrl, placeholder: 'No logo set'),
            ],
          ),
        ),
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: _uploadingLogo ? null : _uploadLogo,
          icon: _uploadingLogo
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.upload),
          label: Text(_uploadingLogo ? 'Uploading...' : 'Upload Logo'),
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
              _preview(_iconUrl, placeholder: 'No icon set'),
            ],
          ),
        ),
        const SizedBox(width: 12),
        ElevatedButton.icon(
          onPressed: _uploadingIcon ? null : _uploadIcon,
          icon: _uploadingIcon
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.upload),
          label: Text(_uploadingIcon ? 'Uploading...' : 'Upload Icon'),
        ),
      ],
    );
  }

  Widget _preview(String? url, {required String placeholder}) {
    const double size = 80;

    if (url == null || url.isEmpty) {
      return Container(
        width: size * 2,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey.shade200,
          border: Border.all(color: Colors.black12),
        ),
        child: Text(placeholder, style: const TextStyle(fontSize: 11, color: Colors.black54)),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        width: size * 2,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Container(
          width: size * 2,
          height: size,
          alignment: Alignment.center,
          color: Colors.grey.shade200,
          child: const Text('Image not available', style: TextStyle(fontSize: 11, color: Colors.black54)),
        ),
      ),
    );
  }
}
