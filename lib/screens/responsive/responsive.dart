import 'package:flutter/material.dart';
import 'package:funderland_indonesia/screens/home/home_page.dart';
import 'package:funderland_indonesia/screens/responsive/responsive_helper.dart';

class Responsive extends StatelessWidget {
  const Responsive({super.key});

  @override
  Widget build(BuildContext context) {
    ResponsiveHelper.isDesktop(context);
    return HomePage();
  }
}
