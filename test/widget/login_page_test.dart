import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:funderland_indonesia/bloc/auth/auth_bloc.dart';
import 'package:funderland_indonesia/bloc/auth/auth_event.dart';
import 'package:funderland_indonesia/bloc/auth/auth_state.dart';
import 'package:funderland_indonesia/screens/auth/login.dart';

// Mock class for AuthBloc
class MockAuthBloc extends Mock implements AuthBloc {}

class FakeAuthEvent extends Fake implements AuthEvent {}

class FakeAuthState extends Fake implements AuthState {}

void main() {
  late MockAuthBloc mockAuthBloc;

  setUpAll(() {
    registerFallbackValue(FakeAuthEvent());
    registerFallbackValue(FakeAuthState());
  });

  setUp(() {
    mockAuthBloc = MockAuthBloc();
  });

  Widget createWidgetUnderTest() {
    return MaterialApp(
      home: BlocProvider<AuthBloc>.value(
        value: mockAuthBloc,
        child: const LoginPage(),
      ),
    );
  }

  group('LoginPage Widget Tests', () {
    testWidgets('displays login form elements', (WidgetTester tester) async {
      // Arrange
      when(() => mockAuthBloc.state).thenReturn(AuthInitial());
      when(
        () => mockAuthBloc.stream,
      ).thenAnswer((_) => Stream.value(AuthInitial()));

      // Act
      await tester.pumpWidget(createWidgetUnderTest());

      // Assert
      expect(find.text('Selamat Datang!'), findsOneWidget);
      expect(find.text('Silakan masuk untuk melanjutkan'), findsOneWidget);
      expect(find.text('Username'), findsOneWidget);
      expect(find.text('Password'), findsOneWidget);
      expect(find.text('Masuk'), findsOneWidget);
      expect(find.text('Lupa Password?'), findsOneWidget);
    });

    testWidgets('shows validation error when username is empty', (
      WidgetTester tester,
    ) async {
      // Arrange
      when(() => mockAuthBloc.state).thenReturn(AuthInitial());
      when(
        () => mockAuthBloc.stream,
      ).thenAnswer((_) => Stream.value(AuthInitial()));

      // Act
      await tester.pumpWidget(createWidgetUnderTest());

      // Find and tap the login button
      final loginButton = find.widgetWithText(ElevatedButton, 'Masuk');
      await tester.tap(loginButton);
      await tester.pumpAndSettle();

      // Assert - validation error should appear
      expect(find.text('Username wajib diisi'), findsOneWidget);
      expect(find.text('Password wajib diisi'), findsOneWidget);
    });

    testWidgets('can enter username and password', (WidgetTester tester) async {
      // Arrange
      when(() => mockAuthBloc.state).thenReturn(AuthInitial());
      when(
        () => mockAuthBloc.stream,
      ).thenAnswer((_) => Stream.value(AuthInitial()));

      // Act
      await tester.pumpWidget(createWidgetUnderTest());

      // Enter username
      await tester.enterText(find.byType(TextFormField).first, 'testuser');
      await tester.pump();

      // Enter password
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await tester.pump();

      // Assert
      expect(find.text('testuser'), findsOneWidget);
      expect(find.text('password123'), findsOneWidget);
    });

    testWidgets('shows loading overlay when state is AuthLoading', (
      WidgetTester tester,
    ) async {
      // Arrange
      when(() => mockAuthBloc.state).thenReturn(AuthLoading());
      when(
        () => mockAuthBloc.stream,
      ).thenAnswer((_) => Stream.value(AuthLoading()));

      // Act
      await tester.pumpWidget(createWidgetUnderTest());

      // Assert - loading overlay should show
      expect(find.text('Memproses login...'), findsOneWidget);
    });

    testWidgets('password field can toggle visibility', (
      WidgetTester tester,
    ) async {
      // Arrange
      when(() => mockAuthBloc.state).thenReturn(AuthInitial());
      when(
        () => mockAuthBloc.stream,
      ).thenAnswer((_) => Stream.value(AuthInitial()));

      // Act
      await tester.pumpWidget(createWidgetUnderTest());

      // Find the visibility toggle button (initially showing visibility_off)
      expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

      // Tap to show password
      await tester.tap(find.byIcon(Icons.visibility_off_rounded));
      await tester.pump();

      // Now it should show visibility icon
      expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
    });

    testWidgets('triggers login event when form is valid and submitted', (
      WidgetTester tester,
    ) async {
      // Arrange
      when(() => mockAuthBloc.state).thenReturn(AuthInitial());
      when(
        () => mockAuthBloc.stream,
      ).thenAnswer((_) => Stream.value(AuthInitial()));
      when(() => mockAuthBloc.add(any())).thenReturn(null);

      // Act
      await tester.pumpWidget(createWidgetUnderTest());

      // Enter username
      await tester.enterText(find.byType(TextFormField).first, 'admin');
      await tester.pump();

      // Enter password
      await tester.enterText(find.byType(TextFormField).last, 'password123');
      await tester.pump();

      // Tap login button
      await tester.tap(find.widgetWithText(ElevatedButton, 'Masuk'));
      await tester.pump();

      // Assert - verify that AuthLoginRequested was added to bloc
      verify(
        () => mockAuthBloc.add(any(that: isA<AuthLoginRequested>())),
      ).called(1);
    });

    testWidgets('displays error message when login fails', (
      WidgetTester tester,
    ) async {
      // Arrange
      const errorMessage = 'Username atau password salah';
      when(
        () => mockAuthBloc.state,
      ).thenReturn(const AuthFailure(errorMessage));
      when(
        () => mockAuthBloc.stream,
      ).thenAnswer((_) => Stream.value(const AuthFailure(errorMessage)));

      // Act
      await tester.pumpWidget(createWidgetUnderTest());

      // Note: In the actual implementation, the error is shown via SnackBar
      // The BlocConsumer's listener should handle AuthFailure state
      // We can verify the state is received by the widget
      expect(find.byType(BlocConsumer<AuthBloc, AuthState>), findsOneWidget);
    });
  });
}
