import 'package:dio/dio.dart';
import 'package:funderland_indonesia/models/print_queue_item.dart';

class PrinterApiRepository {
  final Dio dio;
  PrinterApiRepository(this.dio);

  Future<List<PrintQueueItem>> fetchPaidQueue({int? locationId}) async {
    final res = await dio.get(
      '/api/v1/printing/queue',
      queryParameters: {
        'status': 'PAID',
        if (locationId != null) 'location_id': locationId,
      },
    );

    final list = (res.data['data'] as List? ?? const []);
    return list
        .map((e) => PrintQueueItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> markPrinted(String orderId) async {
    await dio.post(
      '/api/v1/printing/mark-printed',
      data: {'order_id': orderId},
    );
  }
}
