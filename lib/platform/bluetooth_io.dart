import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as fbp;

class BluetoothPort {
  static bool get _isMobile {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  static Future<bool> isSupported() async {
    if (!_isMobile) return false;
    try {
      return await fbp.FlutterBluePlus.isSupported;
    } catch (_) {
      return false;
    }
  }

  static Future<List<dynamic>> scanDevices() async {
    if (!_isMobile) throw Exception('Bluetooth scanning hanya Android/iOS');

    if (await fbp.FlutterBluePlus.isSupported == false) {
      throw UnsupportedError('Bluetooth tidak didukung');
    }

    final adapterState = await fbp.FlutterBluePlus.adapterState.first;
    if (adapterState != fbp.BluetoothAdapterState.on) {
      throw Exception('Bluetooth belum dinyalakan');
    }

    await fbp.FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
    final results = await fbp.FlutterBluePlus.scanResults.first;
    final devices = results.map((r) => r.device).toList();
    await fbp.FlutterBluePlus.stopScan();
    return devices;
  }

  static Future<void> connect(dynamic device) async {
    final adapterState = await fbp.FlutterBluePlus.adapterState.first;
    if (adapterState != fbp.BluetoothAdapterState.on) {
      throw Exception('Bluetooth belum dinyalakan');
    }
    await device.connect(timeout: const Duration(seconds: 10));
  }
}
