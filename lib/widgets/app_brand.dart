import 'package:flutter/material.dart';

class AppBrand {
  // Official trademark assets (NOT Firestore)
  static const String appMark = 'assets/branding/app_mark.png';
  static const String appLogo = 'assets/branding/app_logo.png';

  /// Login header logo (always uses asset, because Firestore branding requires login)
  static Widget loginHeaderLogo({double height = 56}) {
    return SizedBox(
      height: height,
      child: Image.asset(
        appLogo,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => CircleAvatar(
          radius: height / 2,
          backgroundColor: Colors.transparent,
          backgroundImage: const AssetImage(appMark),
        ),
      ),
    );
  }

  /// Generic avatar: company icon if available, else fallback to app mark.
  static Widget avatar({String? companyIconUrl, double radius = 18}) {
    final url = (companyIconUrl ?? '').trim();
    if (url.isNotEmpty) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: Colors.transparent,
        backgroundImage: NetworkImage(url),
        onBackgroundImageError: (_, __) {},
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: Colors.transparent,
      backgroundImage: const AssetImage(appMark),
    );
  }
}
