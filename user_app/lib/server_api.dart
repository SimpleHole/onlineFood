// Updated server_api.dart for CLIENT APP
// Replace the existing file with this

import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'dart:convert';
import 'models.dart';

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000',
  );

  final storage = const FlutterSecureStorage();

  Future<void> saveToken(String token) async {
    await storage.write(key: 'jwt_token', value: token);
  }

  Future<String?> getToken() async {
    return await storage.read(key: 'jwt_token');
  }

  Future<void> clearToken() async {
    await storage.delete(key: 'jwt_token');
    await storage.delete(key: 'cart');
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

  Future<Map<String, dynamic>> register(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      final error = jsonDecode(response.body);
      throw Exception(error['detail'] ?? 'Registration failed');
    }
  }

  // --- MENU ---
  Future<List<MenuItem>> getMenu() async {
    final response = await authRequest('GET', '/api/menu');
    final List data = jsonDecode(response.body);
    return data.map((json) => MenuItem.fromJson(json)).toList();
  }

  // --- CART (local storage) ---
  Future<List<CartItem>> getCart() async {
    final cartJson = await storage.read(key: 'cart');
    if (cartJson == null) return [];
    final List data = jsonDecode(cartJson);
    return data.map((item) => CartItem.fromJson(item)).toList();
  }

  Future<void> updateCart(List<CartItem> cart) async {
    final cartJson = jsonEncode(cart.map((c) => c.toJson()).toList());
    await storage.write(key: 'cart', value: cartJson);
  }

  // --- ORDERS ---
  Future<Map<String, dynamic>> createOrder(List<CartItem> cartItems) async {
    final items = cartItems.map((c) => {
          'id': c.item.id,
          'name': c.item.name,
          'price': c.item.price,
          'quantity': c.quantity,
          'description': c.item.description,
        }).toList();

    final response = await authRequest('POST', '/api/orders', body: {'items': items});
    return jsonDecode(response.body);
  }

  Future<List<Order>> getMyOrders() async {
    final response = await authRequest('GET', '/api/orders/active');
    final List data = jsonDecode(response.body);
    return data.map((json) => Order.fromJson(json)).toList();
  }
  Future<String> createPaymentLink(int orderId) async {
  final response = await authRequest('POST', '/api/payment/create', body: {'order_id': orderId});
  final data = jsonDecode(response.body);
  return data['payment_url'];  // Уникальная ссылка с фиксированной суммой
}
}
