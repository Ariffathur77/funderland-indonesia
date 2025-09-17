import 'package:flutter/material.dart';

class ResponsiveHelper {
  // Untuk Mobile (lebar < 650)
  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < 650;

  // Untuk Tablet (lebar antara 650 dan 1100)
  static bool isTablet(BuildContext context) =>
      MediaQuery.of(context).size.width >= 650 &&
      MediaQuery.of(context).size.width < 1100;

  // Untuk Desktop (lebar >= 1100)
  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= 1100;
}
