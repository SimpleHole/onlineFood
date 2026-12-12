import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'server_api.dart';
import 'login_page.dart';
import 'orders_page.dart';
import 'kitchen_page.dart';
import 'menu_page.dart';
import 'websocket_service.dart'; 

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  WebSocketService.connect('admin');
  runApp(const AdminApp());
}

class AdminApp extends StatefulWidget {
  const AdminApp({super.key});

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  int _currentIndex = 0;
  final ApiService _api = ApiService();
  final storage = const FlutterSecureStorage();
  bool _isLoggedIn = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _checkAuth();
  }

  Future<void> _checkAuth() async {
    final token = await storage.read(key: 'jwt_token');
    setState(() {
      _isLoggedIn = token != null;
      _isLoading = false;
    });
  }

  Future<void> _logout() async {
    await _api.clearToken();
    setState(() {
      _isLoggedIn = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Приложение сотрудников столовой',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        textTheme: const TextTheme(
          titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
          bodyLarge: TextStyle(fontSize: 20, color: Colors.white70),
        ),
      ),
      home: _isLoading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _isLoggedIn
              ? Scaffold(
                  appBar: AppBar(
                    title: Text(
                      _currentIndex == 0
                          ? 'Заказы'
                          : _currentIndex == 1
                              ? 'Кухня'
                              : 'Меню',
                    ),
                    backgroundColor: Colors.black,
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.logout, color: Colors.grey),
                        onPressed: _logout,
                      ),
                    ],
                  ),
                  body: IndexedStack(
                    index: _currentIndex,
                    children: const [
                      AdminOrdersPage(),
                      KitchenWorkPage(),
                      AdminMenuManagementPage(),
                    ],
                  ),
                  bottomNavigationBar: BottomNavigationBar(
                    currentIndex: _currentIndex,
                    onTap: (index) => setState(() => _currentIndex = index),
                    selectedItemColor: Colors.orange,
                    items: const [
                      BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'Заказы'),
                      BottomNavigationBarItem(icon: Icon(Icons.restaurant), label: 'Кухня'),
                      BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: 'Меню'),
                    ],
                  ),
                )
              : LoginPage(onLoginSuccess: _checkAuth),
    );
  }
}