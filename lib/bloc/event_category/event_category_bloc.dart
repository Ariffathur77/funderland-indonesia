import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/api/api_service.dart';
import 'package:funderland_indonesia/models/event_category.dart';

part 'event_category_event.dart';
part 'event_category_state.dart';

class CategoryBloc extends Bloc<EventCategoryEvent, EventCategoryState> {
  final ApiService apiService;

  CategoryBloc({required this.apiService}) : super(CategoryInitial()) {
    // Daftarkan semua event handler
    on<FetchCategories>(_onFetchCategories);
    on<AddCategory>(_onAddCategory);
    on<UpdateCategory>(_onUpdateCategory);
    on<DeleteCategory>(_onDeleteCategory);
  }

  void _onFetchCategories(
    FetchCategories event,
    Emitter<EventCategoryState> emit,
  ) async {
    emit(CategoryLoading());
    try {
      final categories = await apiService.getEventCategories();
      emit(CategoryLoaded(categories: categories));
    } catch (e) {
      emit(CategoryError(error: e.toString()));
    }
  }

  void _onAddCategory(
    AddCategory event,
    Emitter<EventCategoryState> emit,
  ) async {
    emit(CategoryLoading());
    try {
      await apiService.createEventCategory(code: event.code, name: event.name);
      emit(
        const CategoryOperationSuccess(
          message: 'Kategori berhasil ditambahkan!',
        ),
      );
      // Setelah berhasil, ambil ulang data terbaru
      add(FetchCategories());
    } catch (e) {
      emit(CategoryError(error: e.toString()));
    }
  }

  void _onUpdateCategory(
    UpdateCategory event,
    Emitter<EventCategoryState> emit,
  ) async {
    emit(CategoryLoading()); // Tampilkan loading saat update
    try {
      await apiService.updateEventCategory(
        categoryId: event.categoryId,
        code: event.code,
        name: event.name,
      );
      emit(
        const CategoryOperationSuccess(
          message: 'Kategori berhasil diperbarui!',
        ),
      );
      add(FetchCategories()); // Muat ulang data
    } catch (e) {
      emit(CategoryError(error: e.toString()));
    }
  }

  void _onDeleteCategory(
    DeleteCategory event,
    Emitter<EventCategoryState> emit,
  ) async {
    // Tidak perlu state loading di sini agar UI tidak berkedip
    try {
      await apiService.deleteEventCategory(event.categoryId);
      emit(
        const CategoryOperationSuccess(message: 'Kategori berhasil dihapus!'),
      );
      // Setelah berhasil, ambil ulang data terbaru
      add(FetchCategories());
    } catch (e) {
      emit(CategoryError(error: e.toString()));
    }
  }
}
