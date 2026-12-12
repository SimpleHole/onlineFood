import 'package:flutter/material.dart';
import 'models.dart';
import 'server_api.dart';

class MenuPage extends StatefulWidget {
  final List<CartItem> cartItems;
  final Function(MenuItem) onAddToCart;
  final Function(MenuItem) onRemoveFromCart;

  const MenuPage({
    super.key,
    required this.cartItems,
    required this.onAddToCart,
    required this.onRemoveFromCart,
  });

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final ApiService _api = ApiService();
  List<MenuItem> _menu = [];
  bool _isLoading = true;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  Future<void> _loadMenu() async {
    try {
      final menu = await _api.getMenu();
      setState(() {
        _menu = menu;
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Меню столовой'),
        backgroundColor: Colors.orange,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Поиск ...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _buildMenuList(),
    );
  }

  Widget _buildMenuList() {
    var filteredMenu = _menu;
    if (_searchQuery.isNotEmpty) {
      filteredMenu = _menu.where((item) =>
          item.name.toLowerCase().contains(_searchQuery) ||
          item.description.toLowerCase().contains(_searchQuery)).toList();
    }

    if (filteredMenu.isEmpty) {
      return const Center(child: Text('Ничего не найдено'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: filteredMenu.length,
      itemBuilder: (context, i) {
        final item = filteredMenu[i];
        final cartIdx = widget.cartItems.indexWhere((c) => c.item.id == item.id);
        final qty = cartIdx != -1 ? widget.cartItems[cartIdx].quantity : 0;

        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            title: Text(
              item.name,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      '${item.price} ₽',
                      style: const TextStyle(fontSize: 18, color: Colors.orange),
                    ),
                    const SizedBox(width: 15),
                    Text(
                      item.quantity > 0 ? 'В наличии: ${item.quantity}' : 'Нет в наличии',
                      style: TextStyle(
                        color: item.quantity > 0 ? Colors.green : Colors.red,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                if (item.description.isNotEmpty)
                  Text(
                    item.description,
                    style: const TextStyle(fontSize: 16, color: Colors.grey),
                  ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (qty > 0)
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 30),
                    onPressed: () => widget.onRemoveFromCart(item),
                  ),
                if (qty > 0)
                  Text(
                    '$qty',
                    style: const TextStyle(fontSize: 20),
                  ),
                IconButton(
                  icon: Icon(
                    Icons.add_circle,
                    color: (item.quantity > qty) ? Colors.orange : Colors.grey,
                    size: 30,
                  ),
                  onPressed: (item.quantity > qty) ? () => widget.onAddToCart(item) : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}