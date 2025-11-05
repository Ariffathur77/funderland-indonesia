import 'package:flutter_bloc/flutter_bloc.dart';
import 'user_management_event.dart';
import 'user_management_state.dart';
import '../../repositories/user_repository.dart';

class UserManagementBloc
    extends Bloc<UserManagementEvent, UserManagementState> {
  final UserRepository userRepository;

  UserManagementBloc({required this.userRepository})
    : super(UserManagementInitial()) {
    on<LoadUsers>(_onLoadUsers);
    on<CreateUserRequested>(_onCreateUser);
    on<UpdateUserRequested>(_onUpdateUser);
    on<DeleteUserRequested>(_onDeleteUser);
  }

  Future<void> _onLoadUsers(
    LoadUsers event,
    Emitter<UserManagementState> emit,
  ) async {
    if (state is! UserManagementLoaded) emit(UserManagementLoading());
    try {
      final users = await userRepository.getUsers();
      emit(UserManagementLoaded(users: users));
    } catch (e) {
      emit(UserManagementFailure(e.toString()));
    }
  }

  Future<void> _onCreateUser(
    CreateUserRequested event,
    Emitter<UserManagementState> emit,
  ) async {
    emit(UserManagementLoading());
    try {
      await userRepository.createUser(
        name: event.name,
        username: event.username,
        email: event.email,
        phone: event.phone,
        password: event.password,
        roleId: event.roleId,
        shift: event.shift,
      );

      // Emit success state for snackbar notification first
      emit(const UserManagementActionSuccess("User berhasil dibuat"));

      // Then reload data
      final users = await userRepository.getUsers();
      emit(UserManagementLoaded(users: users));
    } catch (e) {
      emit(UserManagementFailure(e.toString()));
    }
  }

  Future<void> _onUpdateUser(
    UpdateUserRequested event,
    Emitter<UserManagementState> emit,
  ) async {
    emit(UserManagementLoading());
    try {
      await userRepository.updateUser(
        userId: event.userId,
        name: event.name,
        username: event.username,
        email: event.email,
        phone: event.phone,
        roleId: event.roleId,
        shift: event.shift,
      );

      // Emit success state for snackbar notification first
      emit(const UserManagementActionSuccess("User berhasil diupdate"));

      // Then reload data
      final users = await userRepository.getUsers();
      emit(UserManagementLoaded(users: users));
    } catch (e) {
      emit(UserManagementFailure(e.toString()));
    }
  }

  Future<void> _onDeleteUser(
    DeleteUserRequested event,
    Emitter<UserManagementState> emit,
  ) async {
    emit(UserManagementLoading());
    try {
      await userRepository.deleteUser(userId: event.userId);

      // Emit success state for snackbar notification first
      emit(const UserManagementActionSuccess("User berhasil dihapus"));

      // Then reload data
      final users = await userRepository.getUsers();
      emit(UserManagementLoaded(users: users));
    } catch (e) {
      emit(UserManagementFailure(e.toString()));
    }
  }
}
