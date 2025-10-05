// lib/models/dashboard_response.dart
import 'package:json_annotation/json_annotation.dart';
import 'dashboard.dart';

part 'dashboard_response.g.dart';

@JsonSerializable()
class DashboardResponse {
  final String status;
  final String message;
  final DashboardSummary data;

  DashboardResponse({
    required this.status,
    required this.message,
    required this.data,
  });

  factory DashboardResponse.fromJson(Map<String, dynamic> json) =>
      _$DashboardResponseFromJson(json);

  Map<String, dynamic> toJson() => _$DashboardResponseToJson(this);
}
