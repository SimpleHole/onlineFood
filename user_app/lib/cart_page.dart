import 'package:flutter/material.dart';
import 'models.dart';
import 'server_api.dart';
import 'sbp_api.dart';

class CartPage extends StatefulWidget {
  final List<CartItem> cartItems;
  final VoidCallback onClearCart;
  final VoidCallback onCartUpdated;

  const CartPage({
    super.key,
    required this.cartItems,
    required this.onClearCart,
    required this.onCartUpdated,
  });

  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> with SingleTickerProviderStateMixin {
  final ApiService _api = ApiService();
  bool _isPaying = false;
  List<Order> _myOrders = [];
  bool _isLoadingOrders = true;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadMyOrders();
  }

  Future<void> _loadMyOrders() async {
    try {
      final orders = await _api.getMyOrders();
      setState(() {
        _myOrders = orders;
        _isLoadingOrders = false;
      });
    } catch (e) {
      setState(() => _isLoadingOrders = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ошибка загрузки: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _handlePayment(int total) async {
  if (widget.cartItems.isEmpty) return;
  setState(() => _isPaying = true);

  try {
    // 1. Создаём заказ на сервере
    final order = await _api.createOrder(widget.cartItems);
    
    // 2. Запрашиваем у своего сервера ссылку на оплату
    final paymentUrl = await _api.createPaymentLink(order['id']);
    
    // 3. Открываем СБП экран с этой ссылкой
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => SbpPayScreen(
          paymentUrl: paymentUrl,  // ← ссылка от банка с фикс. суммой
          amount: total.toDouble(),
          onPaymentSuccess: () async {
            // 4. Оплачено!
            widget.onClearCart();
            widget.onCartUpdated();
            await _loadMyOrders();
            // Можно запросить статус заказа у сервера
          },
        ),
      ),
    );
  } catch (e) {
    // Обработка ошибок
  } finally {
    setState(() => _isPaying = false);
  }
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ваш заказ'),
        backgroundColor: Colors.orange,
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Корзина'),
            Tab(text: 'Мои заказы'),
          ],
          labelStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildCartTab(),
          _buildHistoryTab(),
        ],
      ),
    );
  }

  Widget _buildCartTab() {
    if (widget.cartItems.isEmpty) {
      return const Center(child: Text('Корзина пуста', style: TextStyle(fontSize: 22)));
    }

    final total = widget.cartItems.fold(0, (sum, c) => sum + (c.item.price * c.quantity));

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: widget.cartItems.length,
            itemBuilder: (context, i) => ListTile(
              title: Text(
                widget.cartItems[i].item.name,
                style: const TextStyle(fontSize: 20),
              ),
              subtitle: Text(widget.cartItems[i].item.description),
              trailing: Text(
                '${widget.cartItems[i].quantity} шт.',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20.0),
          child: _isPaying
              ? const CircularProgressIndicator(color: Colors.orange)
              : ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 60),
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _handlePayment(total),
                  child: Text('Оплатить через СБП: $total ₽', style: const TextStyle(fontSize: 22)),
                ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab() {
    if (_isLoadingOrders) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_myOrders.isEmpty) {
      return const Center(child: Text('История заказов пуста'));
    }

    return ListView.builder(
      itemCount: _myOrders.length,
      itemBuilder: (context, i) {
        final order = _myOrders[i];
        return Card(
          margin: const EdgeInsets.all(12),
          elevation: 4,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'НОМЕР ЗАКАЗА:',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                Text(
                  order.orderId,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: order.status.iconBackgroundColor,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        order.status.icon,
                        color: order.status.iconColor,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        order.status.displayName,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Text(
                      '${order.totalPrice} ₽',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                
                const SizedBox(height: 16),
                
                const Text(
                  'Состав:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                ...order.items.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '• ${item['name']} × ${item['quantity']}',
                        style: const TextStyle(fontSize: 14),
                      ),
                    )),
              ],
            ),
          ),
        );
      },
    );
  }
}
