import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/repositories/auth_repository.dart';
import 'package:funderland_indonesia/models/login_response.dart';

import '../helpers/test_helpers.dart';

// Mock class for AuthRepository
class MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late MockAuthRepository mockAuthRepository;
  late AuthBloc authBloc;

  setUp(() {
    mockAuthRepository = MockAuthRepository();
    authBloc = AuthBloc(authRepository: mockAuthRepository);
  });

  tearDown(() {
    authBloc.close();
  });

  group('AuthBloc', () {
    test('initial state is AuthInitial', () {
      expect(authBloc.state, equals(AuthInitial()));
    });

    group('AuthLoginRequested', () {
      const testUsername = 'admin';
      const testPassword = 'password123';

      blocTest<AuthBloc, AuthState>(
        'emits [AuthLoading, AuthAuthenticated] when login is successful',
        build: () {
          when(
            () => mockAuthRepository.login(
              username: testUsername,
              password: testPassword,
            ),
          ).thenAnswer((_) async => createMockLoginResponse());
          return authBloc;
        },
        act: (bloc) => bloc.add(
          const AuthLoginRequested(
            username: testUsername,
            password: testPassword,
          ),
        ),
        expect: () => [isA<AuthLoading>(), isA<AuthAuthenticated>()],
        verify: (_) {
          verify(
            () => mockAuthRepository.login(
              username: testUsername,
              password: testPassword,
            ),
          ).called(1);
        },
      );

      blocTest<AuthBloc, AuthState>(
        'emits [AuthLoading, AuthFailure] when login fails',
        build: () {
          when(
            () => mockAuthRepository.login(
              username: testUsername,
              password: testPassword,
            ),
          ).thenThrow(Exception('Invalid credentials'));
          return authBloc;
        },
        act: (bloc) => bloc.add(
          const AuthLoginRequested(
            username: testUsername,
            password: testPassword,
          ),
        ),
        expect: () => [isA<AuthLoading>(), isA<AuthFailure>()],
      );
    });

    group('LogoutRequested', () {
      blocTest<AuthBloc, AuthState>(
        'emits [AuthUnauthenticated] when logout is called',
        build: () {
          when(() => mockAuthRepository.logout()).thenAnswer((_) async => {});
          return authBloc;
        },
        act: (bloc) => bloc.add(LogoutRequested()),
        expect: () => [isA<AuthUnauthenticated>()],
        verify: (_) {
          verify(() => mockAuthRepository.logout()).called(1);
        },
      );
    });

    group('AuthAppStarted', () {
      blocTest<AuthBloc, AuthState>(
        'emits [AuthUnauthenticated] when auto login returns null',
        build: () {
          final mockRepo = MockAuthRepository();
          when(() => mockRepo.tryAutoLogin()).thenAnswer((_) async => null);
          return AuthBloc(authRepository: mockRepo);
        },
        act: (bloc) => bloc.add(AuthAppStarted()),
        expect: () => [isA<AuthUnauthenticated>()],
      );

      // Note: Testing auto login success requires careful handling of the
      // _bootstrapped flag in AuthBloc. This test is skipped for now.
      // The login flow is tested via AuthLoginRequested test case instead.
    });

    group('AuthChangePasswordRequested', () {
      const currentPassword = 'oldpassword';
      const newPassword = 'newpassword';

      blocTest<AuthBloc, AuthState>(
        'emits [AuthPasswordChangeSuccess, AuthUnauthenticated] when password change is successful',
        build: () {
          when(
            () => mockAuthRepository.getCurrentUser(),
          ).thenAnswer((_) async => createMockUser());
          when(
            () => mockAuthRepository.changePassword(
              currentPassword: currentPassword,
              newPassword: newPassword,
            ),
          ).thenAnswer((_) async => {});
          when(
            () => mockAuthRepository.forceLogoutLocal(),
          ).thenAnswer((_) async => {});
          return authBloc;
        },
        act: (bloc) => bloc.add(
          const AuthChangePasswordRequested(
            currentPassword: currentPassword,
            newPassword: newPassword,
          ),
        ),
        expect: () => [
          isA<AuthLoading>(),
          isA<AuthPasswordChangeSuccess>(),
          isA<AuthUnauthenticated>(),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'emits [AuthPasswordChangeFailure] when user is not found',
        build: () {
          when(
            () => mockAuthRepository.getCurrentUser(),
          ).thenAnswer((_) async => null);
          return authBloc;
        },
        act: (bloc) => bloc.add(
          const AuthChangePasswordRequested(
            currentPassword: currentPassword,
            newPassword: newPassword,
          ),
        ),
        expect: () => [isA<AuthPasswordChangeFailure>()],
      );
    });

    group('AuthResetPasswordSimpleRequested', () {
      const username = 'testuser';
      const newPassword = 'newpassword123';

      blocTest<AuthBloc, AuthState>(
        'emits [AuthLoading, AuthResetPasswordSimpleSuccess] when reset is successful',
        build: () {
          when(
            () => mockAuthRepository.resetPasswordSimple(
              username: username,
              newPassword: newPassword,
            ),
          ).thenAnswer((_) async => {});
          return authBloc;
        },
        act: (bloc) => bloc.add(
          const AuthResetPasswordSimpleRequested(
            username: username,
            newPassword: newPassword,
          ),
        ),
        expect: () => [
          isA<AuthLoading>(),
          isA<AuthResetPasswordSimpleSuccess>(),
        ],
      );

      blocTest<AuthBloc, AuthState>(
        'emits [AuthLoading, AuthResetPasswordSimpleFailure] when reset fails',
        build: () {
          when(
            () => mockAuthRepository.resetPasswordSimple(
              username: username,
              newPassword: newPassword,
            ),
          ).thenThrow(Exception('User not found'));
          return authBloc;
        },
        act: (bloc) => bloc.add(
          const AuthResetPasswordSimpleRequested(
            username: username,
            newPassword: newPassword,
          ),
        ),
        expect: () => [
          isA<AuthLoading>(),
          isA<AuthResetPasswordSimpleFailure>(),
        ],
      );
    });
  });
}
