import 'package:flutter/material.dart';
import 'server_api.dart';
import 'models_admin.dart';
import 'websocket_service.dart';

class AdminOrdersPage extends StatefulWidget {
  const AdminOrdersPage({super.key});

  @override
  State<AdminOrdersPage> createState() => _AdminOrdersPageState();
}

class _AdminOrdersPageState extends State<AdminOrdersPage> {
  final ApiService _api = ApiService();
  OrderStatus? filterStatus;
  List<Order> _orders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _setupWebSocket();
  }

  void _setupWebSocket() {
    WebSocketService.listen((event) {
      if (event['event'] == 'order_status_changed' || event['event'] == 'new_order') {
        _loadOrders();
      }
    });
  }

  Future<void> _loadOrders() async {
    try {
      final ordersData = await _api.getAllOrders(
        statusFilter: filterStatus?.name,
      );
      setState(() {
        _orders = ordersData.map((o) => Order.fromJson(o)).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _updateStatus(Order order, String newStatus) async {
    try {
      await _api.updateOrderStatus(order.id, newStatus);
      await _loadOrders();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Очистить историю?'),
        content: const Text('Это действие безвозвратно удалит все завершенные заказы.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _api.clearOrderHistory();
        await _loadOrders();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('История очищена'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  String _getNextStatus(OrderStatus current) {
    switch (current) {
      case OrderStatus.pending:
        return 'preparing';
      case OrderStatus.preparing:
        return 'ready';
      case OrderStatus.ready:
        return 'delivered';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.delete_sweep, color: Colors.redAccent),
                onPressed: _clearHistory,
                tooltip: 'Очистить историю',
              ),
              const SizedBox(width: 10),
              FilterChip(
                label: const Text('Все'),
                selected: filterStatus == null,
                onSelected: (_) {
                  setState(() => filterStatus = null);
                  _loadOrders();
                },
                backgroundColor: Colors.grey[800],
                selectedColor: Colors.orange,
              ),
              const SizedBox(width: 8),
              ...OrderStatus.values.map((status) => FilterChip(
                    label: Text(status.displayName),
                    selected: filterStatus == status,
                    onSelected: (_) {
                      setState(() => filterStatus = status);
                      _loadOrders();
                    },
                    backgroundColor: Colors.grey[800],
                    selectedColor: Colors.orange,
                  )),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _orders.isEmpty
                  ? const Center(child: Text('Нет заказов в этой категории'))
                  : ListView.builder(
                      itemCount: _orders.length,
                      itemBuilder: (context, i) {
                        final order = _orders[i];
                        final isDelivered = order.status == OrderStatus.delivered;
                        final nextStatus = _getNextStatus(order.status);

                        return Card(
                          color: const Color(0xFF1E1E1E),
                          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          child: ListTile(
                            title: Text(
                              '#${order.orderId} — ${order.totalPrice} ₽',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(order.status.displayName),
                                Text(
                                  'Позиций: ${order.items.length}',
                                  style: const TextStyle(fontSize: 12, color: Colors.white54),
                                ),
                              ],
                            ),
                            trailing: isDelivered
                                ? const Icon(Icons.check_circle, color: Colors.green, size: 32)
                                : ElevatedButton(
                                    onPressed: nextStatus.isNotEmpty
                                        ? () => _updateStatus(order, nextStatus)
                                        : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.orange,
                                    ),
                                    child: Text(order.status.nextActionName),
                                  ),
                            onTap: () => _showOrderDetails(order),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  void _showOrderDetails(Order order) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Заказ #${order.orderId}'),
        content: Container(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Статус: ${order.status.displayName}'),
              const SizedBox(height: 8),
              Text('Сумма: ${order.totalPrice} ₽', style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              const Text('Состав:', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...order.items.map((item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('• ${item['name']} × ${item['quantity']} = ${(item['price'] ?? 0) * (item['quantity'] ?? 1)} ₽'),
                  )),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }
}
