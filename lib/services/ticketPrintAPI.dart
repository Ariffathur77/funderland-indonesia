import 'package:dio/dio.dart';

class TicketPrintApi {
  final Dio dio;

  TicketPrintApi(this.dio);

  // ==========================================================
  // SELECTED PRINTER
  // ==========================================================

  /// 🔹 GET selected printer by location
  Future<Map<String, dynamic>> getSelectedPrinter({
    required int locationId,
  }) async {
    final res = await dio.get(
      '/printing/selected',
      queryParameters: {'location_id': locationId},
    );

    return res.data;
  }

  /// 🔹 SAVE selected printer (dipakai tombol Simpan Printer)
  Future<void> saveSelectedPrinter({
    required int locationId,
    required String printerName,
    required String agentDeviceId,
  }) async {
    await dio.post(
      '/printing/selected',
      data: {
        'location_id': locationId,
        'printer_name': printerName,
        'agent_device_id': agentDeviceId,
        'paper_size': '80mm',
      },
    );
  }

  // ==========================================================
  // PRINT BOOKING
  // ==========================================================

  /// 🔹 sesuai backend: /api/v1/bookings/<order_id>/print
  Future<void> printBookingByOrderId({
    required String orderId,
    required String deviceId,
    required String printerName,
    int copies = 1,
  }) async {
    await dio.post(
      '/bookings/$orderId/print',
      data: {
        'device_id': deviceId,
        'printer_name': printerName,
        'copies': copies,
      },
    );
  }

  /// 🔹 alias supaya kode lama tidak error
  Future<void> printBooking({
    required String orderId,
    required String deviceId,
    required String printerName,
    int copies = 1,
  }) {
    return printBookingByOrderId(
      orderId: orderId,
      deviceId: deviceId,
      printerName: printerName,
      copies: copies,
    );
  }

  // ==========================================================
  // PRINTER STATUS (optional tapi recommended)
  // ==========================================================

  Future<Map<String, dynamic>> getPrinterStatus({
    required int locationId,
  }) async {
    final res = await dio.get(
      '/printing/selected/status',
      queryParameters: {'location_id': locationId},
    );

    return res.data;
  }
}
