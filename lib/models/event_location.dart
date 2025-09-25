import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'event_location.g.dart';

@JsonSerializable()
class EventLocation extends Equatable {
  final int id;
  final String name;
  final String address; // Berdasarkan JSON Anda, address tidak boleh null
  final double latitude;
  final double longitude;

  const EventLocation({
    required this.id,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  factory EventLocation.fromJson(Map<String, dynamic> json) =>
      _$EventLocationFromJson(json);
  Map<String, dynamic> toJson() => _$EventLocationToJson(this);

  @override
  List<Object?> get props => [id, name, address, latitude, longitude];
}
