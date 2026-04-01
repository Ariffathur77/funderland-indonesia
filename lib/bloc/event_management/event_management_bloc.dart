import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/event_management.dart';
import 'package:funderland_indonesia/repositories/event_management_repository.dart';

part 'event_management_event.dart';
part 'event_management_state.dart';

class EventManagementBloc
    extends Bloc<EventManagementEvent, EventManagementState> {
  final EventManagementRepository _repository;

  // ✅ simpan parameter terakhir LoadEvents
  String? _lastQuery;
  int? _lastLocationId;
  String? _lastSortBy;
  int _lastPage = 1;
  int _lastPerPage = 20;

  EventManagementBloc({required EventManagementRepository repository})
    : _repository = repository,
      super(EventManagementInitial()) {
    on<LoadEvents>(_onLoadEvents);
    on<LoadEventById>(_onLoadEventById);
    on<CreateEvent>(_onCreateEvent);
    on<UpdateEvent>(_onUpdateEvent);
    on<DeleteEvent>(_onDeleteEvent);
  }

  // ============================================================
  // ✅ Normalisasi banner URL
  // ============================================================
  String? _normalizeBannerUrl(String? url) {
    if (url == null) return null;
    var u = url.trim();
    if (u.isEmpty) return null;

    // 🚫 jangan pernah pakai blob: sebagai bannerImage permanen
    if (u.startsWith('blob:')) return null;

    if (u.startsWith('//')) u = 'https:$u';
    if (u.startsWith('http://')) u = 'https://${u.substring(7)}';

    u = u.replaceFirst('/uploads/uploads/', '/uploads/');

    if (u.startsWith('/uploads/')) {
      u = 'https://funderlandindonesia.com';
    }

    return u;
  }

  String? _withCacheBust(String? url) {
    if (url == null || url.trim().isEmpty) return url;
    final ts = DateTime.now().millisecondsSinceEpoch;
    return url.contains('?') ? '$url&v=$ts' : '$url?v=$ts';
  }

  EventManagement _fixEvent(EventManagement e, {bool bustCache = false}) {
    final fixed = _normalizeBannerUrl(e.bannerImage);
    final finalUrl = bustCache ? _withCacheBust(fixed) : fixed;

    if (finalUrl == e.bannerImage) return e;
    return e.copyWith(bannerImage: finalUrl);
  }

  // ============================================================
  // ✅ Harga efektif
  // ============================================================
  int _getEffectivePrice(EventManagement e, DateTime now) {
    final start = DateTime(
      e.startDate.year,
      e.startDate.month,
      e.startDate.day,
    );
    final end = DateTime(
      e.endDate.year,
      e.endDate.month,
      e.endDate.day,
      23,
      59,
      59,
    );

    final isActiveToday =
        now.isAfter(start.subtract(const Duration(seconds: 1))) &&
        now.isBefore(end);

    final isWeekendToday =
        now.weekday == DateTime.saturday || now.weekday == DateTime.sunday;

    final baseTicket = e.ticketPrice ?? 0;
    final baseWeekend = e.weekendPrice ?? baseTicket;

    // ✅ PROMO logic
    if (e.promoEnabled) {
      final promoBase = e.promoPrice ?? baseTicket;
      final promoWeekend = e.promoWeekendPrice ?? promoBase;
      return (isActiveToday && isWeekendToday) ? promoWeekend : promoBase;
    }

    return (isActiveToday && isWeekendToday) ? baseWeekend : baseTicket;
  }

  List<EventManagement> _sortClientSide(
    List<EventManagement> input,
    String sortBy,
  ) {
    final now = DateTime.now();
    final list = List<EventManagement>.from(input);

    int compareName(EventManagement a, EventManagement b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());

    list.sort((a, b) {
      final priceA = _getEffectivePrice(a, now);
      final priceB = _getEffectivePrice(b, now);

      if (priceA == priceB) return compareName(a, b);
      if (sortBy == 'price_asc') return priceA.compareTo(priceB);
      if (sortBy == 'price_desc') return priceB.compareTo(priceA);
      return 0;
    });

    return list;
  }

  // ============================================================
  // LOAD EVENTS
  // ============================================================
  Future<void> _onLoadEvents(
    LoadEvents event,
    Emitter<EventManagementState> emit,
  ) async {
    // ✅ simpan params terakhir
    _lastQuery = event.query;
    _lastLocationId = event.locationId;
    _lastSortBy = event.sortBy;
    _lastPage = event.page ?? 1;
    _lastPerPage = event.perPage ?? 20;

    emit(EventManagementLoading());

    try {
      final response = await _repository.getEvents(
        query: event.query,
        locationId: event.locationId,
        sortBy: event.sortBy,
        page: _lastPage,
        perPage: _lastPerPage,
      );

      final rawEvents = (response['events'] as List<EventManagement>);
      final pagination = (response['pagination'] as Map<String, dynamic>);

      final normalized = rawEvents.map((e) => _fixEvent(e)).toList();

      final locId = event.locationId;
      final filtered = (locId != null)
          ? normalized.where((e) => e.location.id == locId).toList()
          : normalized;

      final sort = event.sortBy?.trim();
      final events = (sort == 'price_asc' || sort == 'price_desc')
          ? _sortClientSide(filtered, sort!)
          : List<EventManagement>.from(filtered);

      emit(EventManagementLoaded(events, pagination: pagination));
    } catch (e) {
      emit(EventManagementError(message: "Terjadi kesalahan: $e"));
    }
  }

  // ============================================================
  // LOAD DETAIL
  // ============================================================
  Future<void> _onLoadEventById(
    LoadEventById event,
    Emitter<EventManagementState> emit,
  ) async {
    emit(EventManagementLoading());
    try {
      final detail = await _repository.getEventById(event.id);
      emit(EventDetailLoaded(_fixEvent(detail)));
    } catch (e) {
      emit(EventManagementError(message: "Terjadi kesalahan: $e"));
    }
  }

  // ============================================================
  // CREATE
  // ============================================================
  Future<void> _onCreateEvent(
    CreateEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;
    try {
      await _repository.createEvent(event.event);

      // ✅ paling aman: refetch list biar pasti dapat URL server (bukan blob)
      add(
        LoadEvents(
          query: _lastQuery,
          locationId: _lastLocationId,
          sortBy: _lastSortBy,
          page: _lastPage,
          perPage: _lastPerPage,
        ),
      );
    } catch (e) {
      emit(EventManagementError(message: "Gagal membuat event: $e"));
      emit(currentState);
    }
  }

  // ============================================================
  // UPDATE
  // ============================================================
  Future<void> _onUpdateEvent(
    UpdateEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;

    try {
      final updatedRaw = await _repository.updateEvent(event.id, event.event);

      // ✅ pastikan banner = URL server + cache bust
      final safeUpdated = _fixEvent(updatedRaw, bustCache: true);

      // ✅ update state list sekarang juga (biar UI langsung berubah)
      if (currentState is EventManagementLoaded) {
        final updatedList = currentState.events.map((e) {
          return e.id == safeUpdated.id ? safeUpdated : e;
        }).toList();

        emit(
          EventManagementLoaded(
            updatedList,
            pagination: currentState.pagination,
          ),
        );
      }

      // ✅ lalu refetch list dari server (paling aman dari kasus blob/cached)
      add(
        LoadEvents(
          query: _lastQuery,
          locationId: _lastLocationId,
          sortBy: _lastSortBy,
          page: _lastPage,
          perPage: _lastPerPage,
        ),
      );
    } catch (e) {
      emit(EventManagementError(message: "Gagal memperbarui event: $e"));
      emit(currentState);
    }
  }

  // ============================================================
  // DELETE
  // ============================================================
  Future<void> _onDeleteEvent(
    DeleteEvent event,
    Emitter<EventManagementState> emit,
  ) async {
    final currentState = state;

    if (currentState is EventManagementLoaded) {
      final optimisticList = currentState.events
          .where((e) => e.id != event.id)
          .toList();
      emit(
        EventManagementLoaded(
          optimisticList,
          pagination: currentState.pagination,
        ),
      );

      try {
        await _repository.deleteEvent(event.id);

        // ✅ refresh list
        add(
          LoadEvents(
            query: _lastQuery,
            locationId: _lastLocationId,
            sortBy: _lastSortBy,
            page: _lastPage,
            perPage: _lastPerPage,
          ),
        );
      } catch (e) {
        emit(EventManagementError(message: "Gagal menghapus event: $e"));
        emit(currentState);
      }
    }
  }
}
