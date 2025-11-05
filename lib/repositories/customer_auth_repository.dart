import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:funderland_indonesia/api/api_client.dart';
import 'package:funderland_indonesia/models/login_response.dart';

class CustomerAuthRepository {
  final ApiClient _apiClient;
  static const String _tokenKey = 'customer_auth_token';
  static const String _userDataKey = 'customer_user_data';

  CustomerAuthRepository({required ApiClient apiClient})
    : _apiClient = apiClient;

  Future<User> login({required String phone, required String password}) async {
    final response = await _apiClient.post(
      '/customer/auth/login',
      body: {'phone': phone, 'password': password},
    );
    // Parse the response - it has status, message, data structure
    if (response is Map<String, dynamic>) {
      final loginData = response['data'];
      if (loginData is Map<String, dynamic>) {
        final loginResponse = LoginResponse.fromJson(response);
        await _saveSession(loginResponse);
        return loginResponse.user;
      }
    }

    throw Exception('Invalid response format from customer login');
  }

  Future<User> register({
    required String name,
    required String username,
    required String email,
    required String phone,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/customer/auth/register',
      body: {
        'name': name,
        'username': username,
        'email': email,
        'phone': phone,
        'password': password,
      },
    );

    // Parse the response - it has status, message, data structure
    if (response is Map<String, dynamic>) {
      final loginData = response['data'];
      if (loginData is Map<String, dynamic>) {
        final loginResponse = LoginResponse.fromJson(response);
        await _saveSession(loginResponse);
        return loginResponse.user;
      }
    }

    throw Exception('Invalid response format from customer register');
  }

  Future<User?> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    if (token == null) return null;
    try {
      // Add timeout to prevent hanging
      final response = await _apiClient
          .get(
            '/customer/auth/me',
            useCustomerToken: true,
          ) // Use customer-specific endpoint for auto-login
          .timeout(
            const Duration(seconds: 8),
            onTimeout: () {
              throw Exception("Customer auto-login timeout");
            },
          );
      final user =
          response is Map<String, dynamic> && response.containsKey('data')
          ? User.fromJson(response['data'])
          : User.fromJson(response);
      await prefs.setString(_userDataKey, jsonEncode(user.toJson()));
      return user;
    } catch (e) {
      await _clearSession();
      return null;
    }
  }

  Future<void> logout() async {
    try {
      // Try to call customer logout API
      await _apiClient.post('/customer/auth/logout', body: {});
    } catch (e) {
      // Ignore error from API, proceed with local cleanup
    } finally {
      // Always clear local session
      await _clearSession();
    }
  }

  Future<void> _saveSession(LoginResponse loginResponse) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, loginResponse.token);
    await prefs.setString(
      _userDataKey,
      jsonEncode(loginResponse.user.toJson()),
    );
  }

  Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_userDataKey);
  }

  Future<User?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString(_userDataKey);
    if (userData == null) return null;

    try {
      final userJson = jsonDecode(userData);
      return User.fromJson(userJson);
    } catch (e) {
      return null;
    }
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
    required String confirmNewPassword,
  }) async {
    try {
      final response = await _apiClient.post(
        '/customer/auth/change-password',
        body: {
          'old_password': oldPassword,
          'new_password': newPassword,
          'confirm_new_password': confirmNewPassword,
        },
      );
      // Check if response indicates success
      if (response is Map<String, dynamic>) {
        final status = response['status'];
        final message = response['message'];

        if (status == 'success' || status == true) {
          return;
        } else {
          final errorMessage = message ?? 'Failed to change customer password';
          throw Exception(errorMessage);
        }
      } else {
        throw Exception(
          'Invalid response format from customer change password server',
        );
      }
    } catch (e) {
      // If it's an ApiException from the API client, extract the message
      if (e is ApiException) {
        final errorMessage = e.message;
        throw Exception(errorMessage);
      }

      // Re-throw other exceptions
      rethrow;
    }
  }

  /// Mengirim QR code tiket melalui WhatsApp menggunakan endpoint yang benar
  Future<Map<String, dynamic>> sendTicketBarcodeViaWhatsApp({
    required String transactionId,
    required String customerPhone,
    required String barcodeMessage,
  }) async {
    try {
      // Gunakan endpoint yang sudah diperbaiki backend: /send-message dengan qrCode parameter
      final response = await _apiClient.post(
        '/send-message',
        body: {
          'number': customerPhone,
          'message': barcodeMessage, // Event name as caption
          'qrCode': transactionId, // Send transaction ID as QR code data
        },
      );

      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Customer Transactions methods - using dedicated /customer/transactions endpoint
  Future<List<Map<String, dynamic>>> getCustomerTransactions({
    String? searchQuery,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final response = await _apiClient.get(
        '/customer/transactions',
        useCustomerToken: true,
        queryParameters: {
          if (searchQuery != null && searchQuery.isNotEmpty)
            'search': searchQuery,
          if (startDate != null)
            'start_date': startDate.toIso8601String().split('T')[0],
          if (endDate != null)
            'end_date': endDate.toIso8601String().split('T')[0],
        },
      );
      List<Map<String, dynamic>> transactions = [];
      if (response is Map<String, dynamic>) {
        // Check for success field first (standard backend format)
        final success = response['success'];
        final status = response['status'];

        if (success == true || status == 'success') {
          if (response.containsKey('data')) {
            final data = response['data'];
            if (data is List) {
              transactions = data
                  .map((item) => item as Map<String, dynamic>)
                  .toList();
            } else if (data is Map<String, dynamic> &&
                data.containsKey('transactions')) {
              // Handle nested structure: data.transactions
              final nestedTransactions = data['transactions'];
              if (nestedTransactions is List) {
                transactions = nestedTransactions
                    .map((item) => item as Map<String, dynamic>)
                    .toList();
              }
            } else {}
          } else {}
        } else {
          final message = response['message'] ?? 'Unknown error';
          throw Exception('API Error: $message');
        }
      } else if (response is List) {
        transactions = response
            .map((item) => item as Map<String, dynamic>)
            .toList();
      } else {}

      if (transactions.isNotEmpty) {
      } else {}

      return transactions;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getCustomerTransactionById(
    String transactionId,
  ) async {
    try {
      // Use the dedicated /customer/transactions/<id> endpoint for customer transaction details
      String apiEndpoint = '/customer/transactions/$transactionId';

      final response = await _apiClient.get(
        apiEndpoint,
        useCustomerToken: true,
      );

      if (response is Map<String, dynamic>) {
        // Check for success field first (standard backend format)
        final success = response['success'];
        final status = response['status'];

        if (success == true || status == 'success') {
          if (response.containsKey('data')) {
            final data = response['data'];
            if (data is Map<String, dynamic>) {
              return data;
            }
          } else {
            return response;
          }
        } else {
          final message = response['message'] ?? 'Unknown error';
          throw Exception('API Error: $message');
        }
      }

      throw Exception('Invalid response format for transaction detail');
    } catch (e) {
      rethrow;
    }
  }
}
