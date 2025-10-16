// ignore: deprecated_member_use
import 'dart:html';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';

Widget buildMapIframe(String url) {
  const String viewType = 'google-maps-iframe';

  // Daftarkan iframe Google Maps
  // ignore: undefined_prefixed_name
  ui.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
    final IFrameElement iframe = IFrameElement()
      ..src = url
      ..style.border = '0'
      ..width = '100%'
      ..height = '450'
      ..allowFullscreen = true
      ..setAttribute('loading', 'lazy')
      ..setAttribute('referrerpolicy', 'no-referrer-when-downgrade');
    return iframe;
  });

  return const HtmlElementView(viewType: viewType);
}
