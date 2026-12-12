import 'package:flutter/material.dart';
import 'server_api.dart';
import 'models_admin.dart';

class AdminMenuManagementPage extends StatefulWidget {
  const AdminMenuManagementPage({super.key});

  @override
  State<AdminMenuManagementPage> createState() => _AdminMenuManagementPageState();
}

class _AdminMenuManagementPageState extends State<AdminMenuManagementPage> {
  final ApiService _api = ApiService();
  List<MenuItem> _menu = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  Future<void> _loadMenu() async {
    try {
      final menuData = await _api.getMenu();
      setState(() {
        _menu = menuData.map((item) => MenuItem.fromJson(item)).toList();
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

  Future<void> _deleteItem(int id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить блюдо?'),
        content: Text('Вы уверены, что хотите удалить "$name"?'),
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
        await _api.deleteMenuItem(id);
        await _loadMenu();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Блюдо удалено'), backgroundColor: Colors.green),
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

  void _showEditor(BuildContext context, [MenuItem? item]) {
  final nameCtrl = TextEditingController(text: item?.name ?? '');
  final priceCtrl = TextEditingController(text: item?.price.toString() ?? '');
  final descCtrl = TextEditingController(text: item?.description ?? '');
  final qtyCtrl = TextEditingController(text: item?.quantity.toString() ?? '0');

  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(item == null ? 'Новое блюдо' : 'Редактировать'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Название'),
            ),
            TextField(
              controller: priceCtrl,
              decoration: const InputDecoration(labelText: 'Цена'),
              keyboardType: TextInputType.number,
            ),
            TextField(
              controller: qtyCtrl,
              decoration: const InputDecoration(labelText: 'Количество в наличии (шт.)'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Описание состава (ингредиенты)'),
              maxLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        ElevatedButton(
          onPressed: () async {
            final newItem = MenuItem(
              id: item?.id,
              name: nameCtrl.text,
              price: int.tryParse(priceCtrl.text) ?? 0,
              description: descCtrl.text,
              quantity: int.tryParse(qtyCtrl.text) ?? 0,
            );

            try {
              if (item == null) {
                // Для нового блюда - просто передаём данные без id
                await _api.addMenuItem({
                  'name': newItem.name,
                  'price': newItem.price,
                  'description': newItem.description,
                  'quantity': newItem.quantity,
                });
              } else {
                // Для редактирования - передаём id
                await _api.updateMenuItem(int.parse(item.id!), {
                  'name': newItem.name,
                  'price': newItem.price,
                  'description': newItem.description,
                  'quantity': newItem.quantity,
                });
              }
              Navigator.pop(context);
              await _loadMenu();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Сохранено'), backgroundColor: Colors.green),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Ошибка: $e'), backgroundColor: Colors.red),
                );
              }
            }
          },
          child: const Text('Сохранить'),
        ),
      ],
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.blueAccent,
        onPressed: () => _showEditor(context, null),
        child: const Icon(Icons.add, color: Colors.white),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _menu.isEmpty
              ? const Center(child: Text('Меню пусто'))
              : ListView.separated(
                  itemCount: _menu.length,
                  separatorBuilder: (ctx, i) => const Divider(color: Colors.white10),
                  itemBuilder: (context, i) {
                    final item = _menu[i];
                    return ListTile(
                      title: Text(item.name, style: const TextStyle(fontSize: 20, color: Colors.white)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.description, style: const TextStyle(fontSize: 14, color: Colors.grey)),
                          Text(
                            'Цена: ${item.price} ₽ | В наличии: ${item.quantity} шт.',
                            style: const TextStyle(color: Colors.greenAccent),
                          ),
                        ],
                      ),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.blue),
                            onPressed: () => _showEditor(context, item),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete, color: Colors.redAccent),
                            onPressed: () => _deleteItem(int.parse(item.id!), item.name),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}