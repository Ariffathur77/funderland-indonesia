// import 'package:bloc/bloc.dart';
// import 'package:equatable/equatable.dart';
// import 'package:funderland_indonesia/api/api_service.dart';
// import 'package:funderland_indonesia/models/event_management.dart';

// part 'active_events_event.dart';
// part 'active_events_state.dart';

// class ActiveEventsBloc extends Bloc<ActiveEventsEvent, ActiveEventsState> {
//   final ApiService apiService;

//   ActiveEventsBloc({required this.apiService}) : super(ActiveEventsInitial()) {
//     on<FetchActiveEvents>((event, emit) async {
//       emit(ActiveEventsLoading());
//       try {
//         // Panggil method baru di ApiService
//         final events = await apiService.getActiveEvents();
//         emit(ActiveEventsLoaded(events));
//       } catch (e) {
//         emit(ActiveEventsError(e.toString()));
//       }
//     });
//   }
// }
