import 'package:flutter/material.dart';

class MapIframe extends StatelessWidget {
  final String mapUrl;

  const MapIframe({super.key, required this.mapUrl});

  @override
  Widget build(BuildContext context) {
    return const Center(child: Text('Map not available on this platform'));
  }
}
