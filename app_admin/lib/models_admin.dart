class MenuItem {
  final String? id;
  final String name;
  final int price;
  final String description;
  final int quantity;

  MenuItem({
    this.id,
    required this.name,
    required this.price,
    this.description = '',
    this.quantity = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'price': price,
        'description': description,
        'quantity': quantity,
      };

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id']?.toString(),
      name: json['name'] ?? '',
      price: json['price'] ?? 0,
      description: json['description'] ?? '',
      quantity: json['quantity'] ?? 0,
    );
  }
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
        return '👨‍🍳 Готовить';
      case OrderStatus.ready:
        return '✅ Готов';
      case OrderStatus.delivered:
        return '🎉 Выдан';
    }
  }

  String get nextActionName {
    switch (this) {
      case OrderStatus.pending:
        return 'В готовку';
      case OrderStatus.preparing:
        return 'Готово';
      case OrderStatus.ready:
        return 'Выдан';
      case OrderStatus.delivered:
        return '';
    }
  }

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

  Order({
    required this.id,
    required this.orderId,
    required this.items,
    required this.totalPrice,
    required this.status,
    this.orderTime,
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
    );
  }
}
