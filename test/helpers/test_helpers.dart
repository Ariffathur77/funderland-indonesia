// Test helpers and utilities
import 'package:funderland_indonesia/models/login_response.dart';

// Helper function to create mock User
User createMockUser({
  int id = 1,
  String name = 'Test User',
  String username = 'testuser',
  String email = 'test@example.com',
  String phone = '081234567890',
  String roleName = 'admin',
  List<String> permissions = const ['view_dashboard', 'manage_booking'],
}) {
  return User(
    id: id,
    name: name,
    username: username,
    email: email,
    phone: phone,
    role: AuthRole(id: 1, name: roleName, permissions: permissions),
    isActive: true,
  );
}

// Helper function to create mock LoginResponse
LoginResponse createMockLoginResponse({
  String token = 'mock_token_12345',
  String refreshToken = 'mock_refresh_token_12345',
  User? user,
}) {
  return LoginResponse(
    status: 'success',
    message: 'Login successful',
    data: LoginData(
      token: token,
      refreshToken: refreshToken,
      user: user ?? createMockUser(),
    ),
  );
}

// Mock data constants
class MockData {
  static const String validUsername = 'admin';
  static const String validPassword = 'password123';
  static const String invalidUsername = 'invalid';
  static const String invalidPassword = 'wrong';
  static const String mockToken = 'mock_token_abc123';
  static const String mockErrorMessage = 'Invalid credentials';
}
