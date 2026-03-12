import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// QR Code utility class for generating QR code images in various formats
class QRCodeHelper {
  /// Generate QR code as base64 PNG string
  static Future<String?> generateQRBase64(String data, {int size = 300}) async {
    if (data.trim().isEmpty) return null;

    try {
      final qrPainter = QrPainter(
        data: data,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H,
      );

      final imageData = await qrPainter.toImageData(size.toDouble());
      if (imageData == null) return null;

      // Extract bytes from the image data
      final bytes = imageData.buffer.asUint8List();
      final base64 = base64Encode(bytes);

      return 'data:image/png;base64,$base64';
    } catch (e) {
      debugPrint('Error generating QR base64: $e');
      return null;
    }
  }

  /// Generate QR code as Uint8List (PNG bytes)
  static Future<Uint8List?> generateQRBytes(
    String data, {
    int size = 300,
  }) async {
    if (data.trim().isEmpty) return null;

    try {
      final qrPainter = QrPainter(
        data: data,
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.H,
      );

      final imageData = await qrPainter.toImageData(size.toDouble());
      if (imageData == null) return null;

      return imageData.buffer.asUint8List();
    } catch (e) {
      debugPrint('Error generating QR bytes: $e');
      return null;
    }
  }

  /// Generate QR code as Widget for display
  static Widget generateQRWidget(
    String data, {
    double size = 150,
    String emptyPlaceholder = 'QR_NOT_AVAILABLE',
  }) {
    final qrData = data.trim().isNotEmpty ? data : emptyPlaceholder;

    return QrImageView(
      data: qrData,
      version: QrVersions.auto,
      size: size,
      gapless: false,
      backgroundColor: Colors.white,
    );
  }

  /// Validate QR code data
  static bool isValidQRData(String? data) {
    if (data == null) return false;
    return data.trim().isNotEmpty;
  }

  /// Extract order ID from QR code data
  static String? extractOrderId(String qrData) {
    final trimmed = qrData.trim();
    if (trimmed.isEmpty) return null;

    // Try to extract order ID if it's in a specific format
    // For example: "ORDER123-TICKET1" or just the order ID
    final parts = trimmed.split('-');
    if (parts.isNotEmpty) {
      return parts[0];
    }

    return trimmed;
  }
}

/// Extension for easier QR code base64 generation
extension QRCodeExtension on String {
  /// Convert this string to QR code base64 PNG
  Future<String?> toQRBase64({int size = 300}) async {
    return QRCodeHelper.generateQRBase64(this, size: size);
  }

  /// Check if this string is valid QR data
  bool get isValidQRData => QRCodeHelper.isValidQRData(this);
}
