part of 'event_category_bloc.dart';

abstract class EventCategoryState extends Equatable {
  const EventCategoryState();

  @override
  List<Object> get props => [];
}

class CategoryInitial extends EventCategoryState {}

class CategoryLoading extends EventCategoryState {}

// State saat data berhasil dimuat
class CategoryLoaded extends EventCategoryState {
  final List<EventCategory> categories; // Hapus "Event" di belakang

  const CategoryLoaded({required this.categories});

  @override
  List<Object> get props => [categories];
}

// State saat operasi (tambah/hapus) berhasil
class CategoryOperationSuccess extends EventCategoryState {
  final String message;
  const CategoryOperationSuccess({required this.message});
  @override
  List<Object> get props => [message];
}

// State saat terjadi error
class CategoryError extends EventCategoryState {
  final String error;

  const CategoryError({required this.error});

  @override
  List<Object> get props => [error];
}
