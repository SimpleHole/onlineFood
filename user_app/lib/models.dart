import 'package:qr_flutter/qr_flutter.dart';
import 'package:flutter/material.dart';

class MenuItem {
  final int id;
  final String name;
  final int price;
  final String description;
  final int quantity;

  MenuItem({
    required this.id,
    required this.name,
    required this.price,
    this.description = '',
    this.quantity = 0,
  });

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      price: json['price'] ?? 0,
      description: json['description'] ?? '',
      quantity: json['quantity'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'description': description,
        'quantity': quantity,
      };
}

class CartItem {
  final MenuItem item;
  int quantity;

  CartItem({required this.item, required this.quantity});

  factory CartItem.fromJson(Map<String, dynamic> json) {
    return CartItem(
      item: MenuItem.fromJson(json['item']),
      quantity: json['quantity'] ?? 1,
    );
  }

  Map<String, dynamic> toJson() => {
        'item': item.toJson(),
        'quantity': quantity,
      };
}

enum OrderStatus {
  pending,
  preparing,
  ready,
  delivered;

  String get displayName {
    switch (this) {
      case OrderStatus.pending:
        return '⏳ Ожидает';
      case OrderStatus.preparing:
        return '👨‍🍳 Готовится';
      case OrderStatus.ready:
        return '✅ Готов';
      case OrderStatus.delivered:
        return '🎉 Выдан';
    }
  }
  IconData get icon {
    switch (this) {
      case OrderStatus.pending:
        return Icons.restaurant; // или Icons.restaurant
      case OrderStatus.preparing:
        return Icons.kitchen;
      case OrderStatus.ready:
        return Icons.check_circle;
      case OrderStatus.delivered:
        return Icons.dinner_dining;
    }
  }

  // Цвет фона для иконки
  Color get iconBackgroundColor {
    switch (this) {
      case OrderStatus.pending:
        return Colors.amber; // желтый
      case OrderStatus.preparing:
        return Colors.orange;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.delivered:
        return Colors.green;
    }
  }

  // Цвет иконки (белый для контраста)
  Color get iconColor => Colors.white;


  static OrderStatus fromString(String value) {
    return OrderStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => OrderStatus.pending,
    );
  }
}

class Order {
  final int id;
  final String orderId;
  final List<dynamic> items;
  final int totalPrice;
  final OrderStatus status;
  final DateTime? orderTime;
  final String qrCode;

  Order({
    required this.id,
    required this.orderId,
    required this.items,
    required this.totalPrice,
    required this.status,
    this.orderTime,
    required this.qrCode,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] ?? 0,
      // Исправлено: сервер возвращает order_id (snake_case)
      orderId: json['order_id']?.toString() ?? json['orderId']?.toString() ?? 'NO_ID',
      items: json['items'] ?? [],
      // Исправлено: сервер возвращает total_price (snake_case)
      totalPrice: json['total_price'] ?? json['totalPrice'] ?? 0,
      status: OrderStatus.fromString(json['status'] ?? 'pending'),
      // Исправлено: сервер возвращает order_time (snake_case)
      orderTime: json['order_time'] != null 
          ? DateTime.tryParse(json['order_time'].toString())
          : (json['orderTime'] != null ? DateTime.tryParse(json['orderTime'].toString()) : null),
      // Исправлено: сервер возвращает qr_code (snake_case)
      qrCode: json['qr_code']?.toString() ?? json['qrCode']?.toString() ?? '',
    );
  }

  Widget get qrCodeWidget {
    if (qrCode.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange, width: 2),
      ),
      child: QrImageView(
        data: qrCode,
        version: QrVersions.auto,
        size: 120.0,
        backgroundColor: Colors.white,
      ),
    );
  }
}
