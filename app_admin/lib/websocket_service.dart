// websocket_service.dart - улучшенная версия
import 'package:web_socket_channel/web_socket_channel.dart';
import 'dart:convert';

import 'server_api.dart';

class WebSocketService {
  static WebSocketChannel? _channel;
  static final List<Function(dynamic)> _listeners = [];
  static String _clientType = '';
  static bool _isReconnecting = false;

  static void connect(String clientType) {
    if (_channel != null) return;
    
    _clientType = clientType;
    final apiUri = Uri.parse(ApiService.baseUrl);
    final wsUri = apiUri.replace(
      scheme: apiUri.scheme == 'https' ? 'wss' : 'ws',
      path: '${apiUri.path}/ws/$clientType',
    );
    _channel = WebSocketChannel.connect(wsUri);
    
    print('WebSocket connected as $clientType');
    
    _channel!.stream.listen(
      (message) {
        try {
          final data = jsonDecode(message);
          print('WebSocket received: $data');
          // Уведомляем всех слушателей
          for (var listener in _listeners) {
            listener(data);
          }
        } catch (e) {
          print('Error parsing WebSocket message: $e');
        }
      },
      onError: (error) {
        print('WebSocket error: $error');
        _channel = null;
        _reconnect();
      },
      onDone: () {
        print('WebSocket disconnected');
        _channel = null;
        _reconnect();
      },
    );
  }

  static void _reconnect() {
    if (_isReconnecting) return;
    _isReconnecting = true;
    
    Future.delayed(const Duration(seconds: 3), () {
      print('Attempting to reconnect WebSocket...');
      _isReconnecting = false;
      if (_clientType.isNotEmpty) {
        connect(_clientType);
      }
    });
  }

  static void listen(Function(dynamic) onMessage) {
    _listeners.add(onMessage);
    if (_channel == null && _clientType.isNotEmpty) {
      connect(_clientType);
    }
  }

  static void removeListener(Function(dynamic) onMessage) {
    _listeners.remove(onMessage);
  }

  static void disconnect() {
    _channel?.sink.close();
    _channel = null;
    _listeners.clear();
  }

  static bool get isConnected => _channel != null;
}