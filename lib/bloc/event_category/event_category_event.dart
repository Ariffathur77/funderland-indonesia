part of 'event_category_bloc.dart';

abstract class EventCategoryEvent extends Equatable {
  const EventCategoryEvent();

  @override
  List<Object> get props => [];
}

/// Event untuk mengambil semua data kategori dari API
class FetchCategories extends EventCategoryEvent {}

/// Event untuk menambahkan kategori baru
class AddCategory extends EventCategoryEvent {
  final String code;
  final String name;

  const AddCategory({required this.code, required this.name});

  @override
  List<Object> get props => [code, name];
}

class UpdateCategory extends EventCategoryEvent {
  final int categoryId;
  final String code;
  final String name;

  const UpdateCategory({
    required this.categoryId,
    required this.code,
    required this.name,
  });

  @override
  List<Object> get props => [categoryId, code, name];
}

class DeleteCategory extends EventCategoryEvent {
  final int categoryId;

  const DeleteCategory({required this.categoryId});

  @override
  List<Object> get props => [categoryId];
}
