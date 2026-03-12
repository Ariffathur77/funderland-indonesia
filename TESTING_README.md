# Pengujian Otomatis - Flutter App

Dokumentasi ini menjelaskan cara menggunakan dan menjalankan pengujian otomatis untuk aplikasi Funderland Indonesia.

## 📋 Struktur Pengujian

```
test/
├── bloc/
│   └── auth_bloc_test.dart      # Unit tests untuk AuthBloc
├── widget/
│   └── login_page_test.dart     # Widget tests untuk halaman login
├── helpers/
│   └── test_helpers.dart        # Helper functions dan mock data
└── widget_test.dart             # Widget test default Flutter

integration_test/
└── app_test.dart                # Integration tests
```

## 🚀 Menjalankan Tests

### Unit Tests dan Widget Tests

```bash
# Menjalankan semua tests
flutter test

# Menjalankan tests spesifik
flutter test test/bloc/
flutter test test/widget/

# Menjalankan dengan coverage report
flutter test --coverage
```

### Integration Tests

```bash
# Menjalankan integration tests
flutter test integration_test/
```

## 📝 Menulis Tests Baru

### 1. Unit Test untuk BLoC

Gunakan `bloc_test` untuk menguji BLoC:

```dart
blocTest<AuthBloc, AuthState>(
  'emits [AuthLoading, AuthAuthenticated] when login is successful',
  build: () {
    when(() => mockRepository.login(...)).thenAnswer((_) async => mockResponse);
    return authBloc;
  },
  act: (bloc) => bloc.add(AuthLoginRequested(username: 'admin', password: 'password')),
  expect: () => [
    isA<AuthLoading>(),
    isA<AuthAuthenticated>(),
  ],
);
```

### 2. Widget Test

Gunakan `flutter_test` untuk menguji widget:

```dart
testWidgets('displays login form', (WidgetTester tester) async {
  await tester.pumpWidget(createWidgetUnderTest());
  
  expect(find.text('Selamat Datang!'), findsOneWidget);
  expect(find.text('Masuk'), findsOneWidget);
});
```

### 3. Integration Test

Gunakan `integration_test` untuk end-to-end testing:

```dart
IntegrationTestWidgetsFlutterBinding.ensureInitialized();

testWidgets('Full login flow', (WidgetTester tester) async {
  await app.main();
  await tester.pumpAndSettle();
  
  // Interaksi dengan UI
  await tester.tap(find.text('Jual Tiket'));
  await tester.pumpAndSettle();
});
```

## 🔧 Dependencies Testing

Dependencies yang sudah ditambahkan di `pubspec.yaml`:

- **flutter_test** - Framework testing Flutter
- **bloc_test** - Testing untuk BLoC pattern
- **mocktail** - Mocking library (tidak perlu register fallback values manual)
- **integration_test** - Integration testing

## ✅ Best Practices

1. **Arrange-Act-Assert** - Struktur test yang jelas
2. **Given-When-Then** - Comment untuk setiap bagian test
3. **Mock External Dependencies** - API, database, dll harus di-mock
4. **Test Naming** - Nama test harus menjelaskan apa yang diuji
5. **One Concern per Test** - Fokuskan satu hal per test

## 📊 Coverage

Untuk melihat coverage report:

```bash
flutter test --coverage
lcov --remove coverage/lcov.info --output-file coverage/filtered.lcov.info --exclude '*/test/*'
genhtml coverage/filtered.lcov.info --output-directory coverage/html
```

## 🔄 CI/CD

GitHub Actions sudah dikonfigurasi di `.github/workflows/flutter_test.yml`:
- Menjalankan tests otomatis pada setiap push
- Build Android APK
- Upload artifact hasil build

## 📚 Referensi

- [Flutter Testing Documentation](https://flutter.dev/docs/testing)
- [bloc_test Package](https://pub.dev/packages/bloc_test)
- [mocktail Package](https://pub.dev/packages/mocktail)
- [Integration Testing](https://flutter.dev/docs/testing/integration)
