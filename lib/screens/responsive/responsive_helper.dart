import 'package:flutter/material.dart';

class ResponsiveHelper {
  // Untuk mobile/tablet
  static bool isMobileOrTablet(BuildContext context) =>
      MediaQuery.of(context).size.width < 1200;

  // Untuk desktop/web
  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= 1200;
}
