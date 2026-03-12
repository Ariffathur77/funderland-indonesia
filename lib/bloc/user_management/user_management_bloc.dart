import 'package:bloc/bloc.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_event.dart';
import 'package:funderland_indonesia/bloc/user_management/user_management_state.dart';
import 'package:funderland_indonesia/models/login_response.dart';
import 'package:funderland_indonesia/repositories/user_repository.dart';

class UserManagementBloc
    extends Bloc<UserManagementEvent, UserManagementState> {
  final UserRepository userRepository;

  // ✅ cache list terakhir supaya UI tidak blank saat action gagal
  List<User> _cacheUsers = const [];

  UserManagementBloc({required this.userRepository})
    : super(const UserManagementInitial()) {
    on<LoadUsers>(_onLoadUsers);
    on<CreateUserRequested>(_onCreateUser);
    on<UpdateUserRequested>(_onUpdateUser);
    on<DeleteUserRequested>(_onDeleteUser);
  }

  Future<void> _onLoadUsers(
    LoadUsers event,
    Emitter<UserManagementState> emit,
  ) async {
    emit(const UserManagementLoading());
    try {
      final users = await userRepository.getUsers();
      _cacheUsers = List<User>.from(users);
      emit(UserManagementLoaded(users: _cacheUsers));
    } catch (e) {
      final msg = _friendlyError(e);

      // ✅ kalau ada cache, jangan blank: tampilkan cache + snackbar via ActionFailure
      if (_cacheUsers.isNotEmpty) {
        emit(UserManagementActionFailure(msg));
        emit(UserManagementLoaded(users: _cacheUsers));
      } else {
        emit(UserManagementFailure(msg));
      }
    }
  }

  Future<void> _onCreateUser(
    CreateUserRequested event,
    Emitter<UserManagementState> emit,
  ) async {
    final prev = _cacheUsers;

    // ✅ jangan pakai UserManagementLoading (itu bikin screen list blank)
    emit(const UserManagementActionLoading());

    try {
      await userRepository.createUser(
        name: event.name,
        username: event.username,
        email: event.email,
        phone: event.phone,
        password: event.password,
        roleId: event.roleId,
        locationIds: event.locationIds,
      );

      final users = await userRepository.getUsers();
      _cacheUsers = List<User>.from(users);

      emit(const UserManagementActionSuccess('User berhasil ditambahkan'));
      emit(UserManagementLoaded(users: _cacheUsers));
    } catch (e) {
      final msg = _friendlyError(e);

      // ✅ snackbar dialog
      emit(UserManagementActionFailure(msg));

      // ✅ balikkan list sebelumnya supaya UI tidak blank
      _cacheUsers = prev;
      emit(UserManagementLoaded(users: _cacheUsers));
    }
  }

  Future<void> _onUpdateUser(
    UpdateUserRequested event,
    Emitter<UserManagementState> emit,
  ) async {
    final prev = _cacheUsers;

    emit(const UserManagementActionLoading());

    try {
      await userRepository.updateUser(
        userId: event.userId,
        name: event.name,
        username: event.username,
        email: event.email,
        phone: event.phone,
        roleId: event.roleId,
        locationIds: event.locationIds,
      );

      final users = await userRepository.getUsers();
      _cacheUsers = List<User>.from(users);

      emit(const UserManagementActionSuccess('User berhasil diperbarui'));
      emit(UserManagementLoaded(users: _cacheUsers));
    } catch (e) {
      final msg = _friendlyError(e);

      emit(UserManagementActionFailure(msg));
      _cacheUsers = prev;
      emit(UserManagementLoaded(users: _cacheUsers));
    }
  }

  Future<void> _onDeleteUser(
    DeleteUserRequested event,
    Emitter<UserManagementState> emit,
  ) async {
    final prev = _cacheUsers;

    emit(const UserManagementActionLoading());

    try {
      await userRepository.deleteUser(userId: event.userId);

      final users = await userRepository.getUsers();
      _cacheUsers = List<User>.from(users);

      emit(const UserManagementActionSuccess('User berhasil dihapus'));
      emit(UserManagementLoaded(users: _cacheUsers));
    } catch (e) {
      final msg = _friendlyError(e);

      emit(UserManagementActionFailure(msg));
      _cacheUsers = prev;
      emit(UserManagementLoaded(users: _cacheUsers));
    }
  }

  String _friendlyError(Object e) {
    final s = e.toString().toLowerCase();

    // mapping error duplicate (sesuaikan dengan API kamu)
    if (s.contains('duplicate') ||
        s.contains('already') ||
        s.contains('sudah digunakan') ||
        s.contains('used')) {
      return 'Username, email, atau telepon sudah digunakan.';
    }

    return e.toString();
  }
}
