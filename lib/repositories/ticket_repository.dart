import 'dart:typed_data';

import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/ticket_response.dart';
import 'package:funderland_indonesia/utils/qr_code_helper.dart';

/// Repository for ticket operations including QR code handling
class TicketRepository {
  final ApiClient _apiClient;

  TicketRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  // ===========================
  // Ticket Status Operations
  // ===========================

  /// Check ticket status (GET - does not update status)
  /// Endpoint: /api/v1/ticket?key=XXX&code=YYY&gate=ZZZ
  Future<TicketData> checkTicketStatus({
    required String key,
    required String code,
    String gate = '',
  }) async {
    try {
      final response = await _apiClient.checkTicketStatus(
        key: key,
        code: code,
        gate: gate,
      );

      if (response is Map<String, dynamic>) {
        final data = response['data'];
        if (data is Map<String, dynamic>) {
          return TicketData.fromJson(data);
        }
      }

      // Return default unavailable ticket if response format is unexpected
      return TicketData(status: 'unknown', code: code, qrCode: '');
    } catch (e) {
      // Return error state
      return TicketData(status: 'error', code: code, qrCode: '');
    }
  }

  /// Use ticket (POST - update status + trigger WhatsApp with QR)
  /// Endpoint: /api/v1/ticket
  Future<TicketData> useTicket({
    required String key,
    required String code,
    String gate = 'masuk',
  }) async {
    try {
      final response = await _apiClient.useTicket(
        key: key,
        code: code,
        gate: gate,
      );

      if (response is Map<String, dynamic>) {
        final data = response['data'];
        if (data is Map<String, dynamic>) {
          return TicketData.fromJson(data);
        }
      }

      // Return default if response format is unexpected
      return TicketData(status: 'unknown', code: code, qrCode: '');
    } catch (e) {
      // Return error state
      return TicketData(status: 'error', code: code, qrCode: '');
    }
  }

  /// Notify all expired tickets
  /// Endpoint: /api/v1/tickets/notify-expired
  Future<NotifyExpiredResponse> notifyExpiredTickets({int? eventId}) async {
    try {
      final body = <String, dynamic>{};
      if (eventId != null) {
        body['event_id'] = eventId;
      }

      final response = await _apiClient.notifyExpiredTickets();

      if (response is Map<String, dynamic>) {
        final data = response['data'];
        if (data is Map<String, dynamic>) {
          return NotifyExpiredResponse.fromJson(data);
        }
      }

      // Default response
      return NotifyExpiredResponse(sent: 0, failed: 0);
    } catch (e) {
      return NotifyExpiredResponse(sent: 0, failed: 0);
    }
  }

  // ===========================
  // QR Code Generation
  // ===========================

  /// Generate QR code base64 from ticket code
  Future<String?> generateQRBase64(String qrData, {int size = 300}) async {
    return QRCodeHelper.generateQRBase64(qrData, size: size);
  }

  /// Generate QR code bytes from ticket code
  Future<Uint8List?> generateQRBytes(String qrData, {int size = 300}) async {
    return QRCodeHelper.generateQRBytes(qrData, size: size);
  }

  // ===========================
  // WhatsApp Notifications with QR
  // ===========================

  /// Send ticket used notification with QR code
  Future<bool> sendTicketUsedNotification({
    required String phoneNumber,
    required String qrCode,
    required String usedAt,
  }) async {
    try {
      // Generate QR base64 if not provided
      final qrBase64 = await generateQRBase64(qrCode);

      await _apiClient.sendTicketUsedNotification(
        phoneNumber: phoneNumber,
        qrCode: qrCode,
        qrBase64: qrBase64 ?? '',
        usedAt: usedAt,
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Send ticket already used notification with QR code
  Future<bool> sendTicketAlreadyUsedNotification({
    required String phoneNumber,
    required String qrCode,
    required String usedAt,
  }) async {
    try {
      // Generate QR base64 if not provided
      final qrBase64 = await generateQRBase64(qrCode);

      await _apiClient.sendTicketAlreadyUsedNotification(
        phoneNumber: phoneNumber,
        qrCode: qrCode,
        qrBase64: qrBase64 ?? '',
        usedAt: usedAt,
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Send ticket expired notification with QR code
  Future<bool> sendTicketExpiredNotification({
    required String phoneNumber,
    required String qrCode,
    required String eventName,
  }) async {
    try {
      // Generate QR base64 if not provided
      final qrBase64 = await generateQRBase64(qrCode);

      await _apiClient.sendTicketExpiredNotification(
        phoneNumber: phoneNumber,
        qrCode: qrCode,
        qrBase64: qrBase64 ?? '',
        eventName: eventName,
      );
      return true;
    } catch (e) {
      return false;
    }
  }

  /// Send custom WhatsApp message with QR code
  Future<bool> sendWhatsAppWithQR({
    required String phoneNumber,
    required String message,
    required String qrBase64,
    String? caption,
  }) async {
    try {
      await _apiClient.sendWhatsAppWithQR(
        phoneNumber: phoneNumber,
        message: message,
        qrBase64: qrBase64,
        caption: caption,
      );
      return true;
    } catch (e) {
      return false;
    }
  }
}
