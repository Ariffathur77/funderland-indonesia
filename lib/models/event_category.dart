import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

part 'event_category.g.dart';

@JsonSerializable()
class EventCategory extends Equatable {
  final int id;
  final String code;
  final String name;

  const EventCategory({
    required this.id,
    required this.code,
    required this.name,
  });

  factory EventCategory.fromJson(Map<String, dynamic> json) =>
      _$EventCategoryFromJson(json);
  Map<String, dynamic> toJson() => _$EventCategoryToJson(this);

  @override
  List<Object?> get props => [id, code, name];
}
