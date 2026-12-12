import 'package:flutter/material.dart';
import 'server_api.dart';
import 'models_admin.dart';
import 'websocket_service.dart';
import 'print_service.dart';

class KitchenWorkPage extends StatefulWidget {
  const KitchenWorkPage({super.key});

  @override
  State<KitchenWorkPage> createState() => _KitchenWorkPageState();
}

class _KitchenWorkPageState extends State<KitchenWorkPage> {
  final ApiService _api = ApiService();
  List<Order> _allOrders = [];
  bool _isLoading = true;
  

  @override
  void initState() {
    super.initState();
    _loadOrders();
    _setupWebSocket();
  }

  void _setupWebSocket() {
    WebSocketService.listen((event) {
      if (event['event'] == 'new_order' || event['event'] == 'order_status_changed') {
        _loadOrders();
      }
    });
  }

  Future<void> _loadOrders() async {
    try {
      // Загружаем ВСЕ заказы (для получения актуальных статусов)
      final ordersData = await _api.getAllOrders();
      _allOrders = ordersData.map((o) => Order.fromJson(o)).toList();
      
      setState(() {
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

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 1. Берем заказы в статусах "Ожидает" И "Готовится"
    final activeOrders = _allOrders
        .where((o) => o.status == OrderStatus.pending || o.status == OrderStatus.preparing)
        .toList();

    if (activeOrders.isEmpty) {
      return const Center(
        child: Text(
          'Новых заказов пока нет 😴',
          style: TextStyle(fontSize: 22, color: Colors.white30),
        ),
      );
    }

    // 2. Сортируем: сначала те, что УЖЕ готовятся, затем старые "Ожидающие"
    activeOrders.sort((a, b) {
      // 1. Приоритет тем, которые УЖЕ готовятся
      if (a.status != b.status) {
        return a.status == OrderStatus.preparing ? -1 : 1;
      }
      // 2. Если статусы одинаковые, сортируем по времени (старые вперед)
      if (a.orderTime != null && b.orderTime != null) {
        return a.orderTime!.compareTo(b.orderTime!); // asc: старые -> новые
      }
      return 0;
    });

    // Берем первый заказ из отсортированного списка
    final currentOrder = activeOrders.first;
    final bool isPreparing = currentOrder.status == OrderStatus.preparing;

    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          // Текст статуса меняется в зависимости от состояния
          Text(
            isPreparing ? 'СЕЙЧАС ГОТОВИМ:' : 'НОВЫЙ ЗАКАЗ (В ОЖИДАНИИ):',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: isPreparing ? Colors.orangeAccent : Colors.redAccent,
            ),
          ),
          Text(
            '#${currentOrder.orderId}',
            style: const TextStyle(fontSize: 100, fontWeight: FontWeight.w900, color: Colors.white),
          ),
          Text(
            '${currentOrder.totalPrice} ₽',
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.greenAccent),
          ),
          const Divider(height: 40, thickness: 2, color: Colors.white24),
          Expanded(
            child: ListView.builder(
              itemCount: currentOrder.items.length,
              itemBuilder: (context, index) {
                final item = currentOrder.items[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${item['name']} x${item['quantity']}',
                        style: const TextStyle(fontSize: 35, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      // Отображение состава (описания)
                      if (item['description'] != null && item['description'].toString().isNotEmpty)
                        Text(
                          '${item['description']}',
                          style: TextStyle(
                            fontSize: 20,
                            color: Colors.white,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
          // КНОПКА ДЕЙСТВИЯ: Меняет текст с "В готовку" на "Готово"
          SizedBox(
            width: double.infinity,
            height: 120,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isPreparing ? Colors.green : Colors.blueAccent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
              ),
              onPressed: () async {
                // ЕСЛИ ЗАКАЗ ТОЛЬКО ПОСТУПИЛ (PENDING), ПЕЧАТАЕМ ЧЕК
                if (currentOrder.status == OrderStatus.pending) {
                  final orderData = {
                    'orderId': currentOrder.orderId,
                    'items': currentOrder.items.map((item) {
                      return {
                        'name': item['name'],
                        'quantity': item['quantity'],
                        'price': item['price'],
                        'description': item['description'] ?? '',
                      };
                    }).toList(),
                    'totalPrice': currentOrder.totalPrice,
                  };
                  await PrintService.printOrderCheck(orderData);
                }
                
                // Меняем статус: pending -> preparing или preparing -> ready
                final newStatus = currentOrder.status == OrderStatus.pending ? 'preparing' : 'ready';
                await _api.updateOrderStatus(currentOrder.id, newStatus);
                await _loadOrders(); // Перезагружаем заказы
              },
              child: Text(
                currentOrder.status.nextActionName.toUpperCase(),
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: Colors.white),
              ),
            ),
          ),
          // Показываем очередь, если есть
          if (activeOrders.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'В очереди: ${activeOrders.length - 1} заказ(ов)',
                style: const TextStyle(fontSize: 16, color: Colors.white54),
              ),
            ),
        ],
      ),
    );
  }
}
