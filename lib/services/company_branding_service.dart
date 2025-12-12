import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class CompanyBranding {
  final String name;
  final String? address;
  final String? phone;
  final String? email;
  final String? website;
  final String? logoUrl;
  final String? iconUrl;

  const CompanyBranding({
    required this.name,
    this.address,
    this.phone,
    this.email,
    this.website,
    this.logoUrl,
    this.iconUrl,
  });

  factory CompanyBranding.fromMap(Map<String, dynamic>? data) {
    final d = data ?? <String, dynamic>{};
    return CompanyBranding(
      name: (d['name'] as String?)?.trim().isNotEmpty == true
          ? (d['name'] as String).trim()
          : 'Mellan TSMS',
      address: d['address'] as String?,
      phone: d['phone'] as String?,
      email: d['email'] as String?,
      website: d['website'] as String?,
      logoUrl: d['logoUrl'] as String?,
      iconUrl: d['iconUrl'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'address': address,
      'phone': phone,
      'email': email,
      'website': website,
      'logoUrl': logoUrl,
      'iconUrl': iconUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

class CompanyBrandingService {
  CompanyBrandingService._();
  static final instance = CompanyBrandingService._();

  final _firestore = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  // ✅ MATCHES YOUR FIRESTORE RULES
  static const String _brandingDocPath = 'companyBranding/default';

  Stream<CompanyBranding?> watchBranding() {
    return _firestore.doc(_brandingDocPath).snapshots().map((snap) {
      if (!snap.exists) return null;
      return CompanyBranding.fromMap(snap.data());
    });
  }

  Future<CompanyBranding?> loadBrandingOnce() async {
    final snap = await _firestore.doc(_brandingDocPath).get();
    if (!snap.exists) return null;
    return CompanyBranding.fromMap(snap.data());
  }

  Future<void> saveCompanyInfo({
    required String name,
    String? address,
    String? phone,
    String? email,
    String? website,
    String? logoUrl,
    String? iconUrl,
  }) async {
    final branding = CompanyBranding(
      name: name,
      address: address,
      phone: phone,
      email: email,
      website: website,
      logoUrl: logoUrl,
      iconUrl: iconUrl,
    );

    await _firestore.doc(_brandingDocPath).set(
      branding.toMap(),
      SetOptions(merge: true),
    );
  }

  // ✅ WEB + ANDROID SAFE: upload bytes, not File()
  Future<String> uploadBrandImage({
    required XFile file,
    required String storagePath,
    String contentType = 'image/png',
  }) async {
    final Uint8List bytes = await file.readAsBytes();
    final ref = _storage.ref().child(storagePath);

    await ref.putData(
      bytes,
      SettableMetadata(contentType: contentType),
    );

    return await ref.getDownloadURL();
  }

  Future<String> uploadLogo(XFile file) {
    return uploadBrandImage(
      file: file,
      storagePath: 'company/logo.png',
      contentType: 'image/png',
    );
  }

  Future<String> uploadIcon(XFile file) {
    return uploadBrandImage(
      file: file,
      storagePath: 'company/icon.png',
      contentType: 'image/png',
    );
  }
}
