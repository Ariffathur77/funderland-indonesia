// lib/helpers/responsive_helper.dart
import 'package:flutter/material.dart';

// Definisikan tipe-tipe layar yang kita kenali
enum ScreenType { mobile, tablet, desktop }

class ResponsiveHelper {
  // Breakpoints (batas ukuran), bisa disesuaikan
  static const double _mobileMaxWidth = 599;
  static const double _tabletMaxWidth = 1199;

  static ScreenType getScreenType(BuildContext context) {
    final double width = MediaQuery.of(context).size.width;
    if (width > _tabletMaxWidth) {
      return ScreenType.desktop;
    }
    if (width > _mobileMaxWidth) {
      return ScreenType.tablet;
    }
    return ScreenType.mobile;
  }
}
