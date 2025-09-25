part of 'auth_bloc.dart';

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {} // State awal, sebelum pengecekan

class AuthLoading
    extends
        AuthState {} // State saat proses (login, register, logout, cek status)

// State saat user berhasil login/autentikasi
class Authenticated extends AuthState {
  final User user;
  const Authenticated({required this.user});
  @override
  List<Object?> get props => [user];
}

// State saat user tidak login/token tidak valid
class Unauthenticated extends AuthState {}

// State untuk menampilkan pesan error sementara
class AuthFailure extends AuthState {
  final String message;
  const AuthFailure({required this.message});
  @override
  List<Object?> get props => [message];
}

class AuthOperationSuccess extends AuthState {
  final String message;
  const AuthOperationSuccess({required this.message});
  @override
  List<Object?> get props => [message];
}
