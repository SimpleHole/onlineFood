// Updated server_api.dart for ADMIN APP
// Replace the existing file with this

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  final storage = FlutterSecureStorage();

  Future<void> saveToken(String token) async {
    await storage.write(key: 'jwt_token', value: token);
  }

  Future<String?> getToken() async {
    return await storage.read(key: 'jwt_token');
  }

  Future<void> clearToken() async {
    await storage.delete(key: 'jwt_token');
  }

  Future<http.Response> authRequest(
    String method,
    String endpoint, {
    dynamic body,
  }) async {
    final token = await getToken();
    final url = Uri.parse('$baseUrl$endpoint');

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };

    switch (method.toUpperCase()) {
      case 'GET':
        return await http.get(url, headers: headers);
      case 'POST':
        return await http.post(url, headers: headers, body: jsonEncode(body));
      case 'PUT':
        return await http.put(url, headers: headers, body: jsonEncode(body));
      case 'PATCH':
        return await http.patch(url, headers: headers, body: jsonEncode(body));
      case 'DELETE':
        return await http.delete(url, headers: headers);
      default:
        throw Exception('Unknown method');
    }
  }

  // --- AUTHENTICATION ---
  Future<Map<String, dynamic>> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      await saveToken(data['access_token']);
      return data['user'];
    } else {
      final error = jsonDecode(response.body);
      throw Exception(error['detail'] ?? 'Login failed');
    }
  }

  // --- MENU (admin) ---
  Future<List<dynamic>> getMenu() async {
    final response = await authRequest('GET', '/api/menu');
    return jsonDecode(response.body);
  }

  Future<void> addMenuItem(Map<String, dynamic> item) async {
    await authRequest('POST', '/api/menu', body: item);
  }

  Future<void> updateMenuItem(int id, Map<String, dynamic> item) async {
    await authRequest('PUT', '/api/menu/$id', body: item);
  }

  Future<void> deleteMenuItem(int id) async {
    await authRequest('DELETE', '/api/menu/$id');
  }

  // --- ORDERS (admin) ---
  Future<List<dynamic>> getAllOrders({String? statusFilter}) async {
    String endpoint = '/api/orders/all';
    if (statusFilter != null && statusFilter.isNotEmpty) {
      endpoint = '/api/orders/all?status=$statusFilter';
    }

    final response = await authRequest('GET', endpoint);
    return jsonDecode(response.body);
  }

  Future<List<Map<String, dynamic>>> getActiveOrders() async {
    final response = await authRequest('GET', '/api/orders/active');
    final List data = jsonDecode(response.body);
    return data.cast<Map<String, dynamic>>();
  }

  Future<void> updateOrderStatus(int orderId, String status) async {
  await authRequest('PATCH', '/api/orders/$orderId/status', body: {'status': status});
}

  Future<void> clearOrderHistory() async {
    await authRequest('DELETE', '/api/orders/history');
  }
}
