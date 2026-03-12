class BluetoothPort {
  static Future<bool> isSupported() async => false;
  static Future<List<dynamic>> scanDevices() async => <dynamic>[];
  static Future<void> connect(dynamic device) async {
    throw Exception('Bluetooth tidak didukung di Web/Desktop.');
  }
}
