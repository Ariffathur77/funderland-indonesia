import 'package:flutter/widgets.dart';

Widget buildMapIframe(String url) {
  // 📱 Fallback untuk platform selain web
  return const Center(child: Text("Map embed hanya tersedia di versi web."));
}
