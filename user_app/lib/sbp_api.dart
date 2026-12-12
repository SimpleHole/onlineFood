import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher_string.dart';

class BankItem {
  final String bankName;
  final String logoURL;
  final String schema;
  final String? packageName;
  final String? webClientUrl;

  const BankItem({
    required this.bankName,
    required this.logoURL,
    required this.schema,
    this.packageName,
    this.webClientUrl,
  });
}

class SbpPayScreen extends StatefulWidget {
  final String paymentUrl;
  final double amount;
  final VoidCallback onPaymentSuccess;

  const SbpPayScreen({
    super.key,
    required this.paymentUrl,
    required this.amount,
    required this.onPaymentSuccess,
  });

  @override
  State<SbpPayScreen> createState() => _SbpPayScreenState();
}

class _SbpPayScreenState extends State<SbpPayScreen> with WidgetsBindingObserver {
  late final ValueNotifier<Map<String, bool>> _statesMapNotifier;
  late final AppLifecycleListener _lifecycleListener;
  bool _isCheckingPayment = false;
  bool _isLoading = true;
  List<BankItem> _banks = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBanks();

    _statesMapNotifier = ValueNotifier<Map<String, bool>>(
      {'wasRestarted': false, 'wasTransited': false},
    );

    _lifecycleListener = AppLifecycleListener(
      onRestart: () {
        _statesMapNotifier.value = {
          'wasRestarted': true,
          'wasTransited': _statesMapNotifier.value['wasTransited'] ?? false,
        };
      },
    );

    _statesMapNotifier.addListener(() {
      final wasRestarted = _statesMapNotifier.value['wasRestarted'] ?? false;
      final wasTransited = _statesMapNotifier.value['wasTransited'] ?? false;
      if (wasRestarted && wasTransited && !_isCheckingPayment) {
        _checkPaymentStatus();
      }
    });
  }

  Future<void> _loadBanks() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    
    try {
      final response = await http.get(
        Uri.parse('https://qr.nspk.ru/proxyapp/c2bmembers.json'),
        headers: {
          'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36',
        },
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final decodedMap = jsonDecode(response.body) as Map<String, dynamic>;
        final bankList = decodedMap['dictionary'] as List;
        final mappedList = <BankItem>[];
        
        for (final item in bankList) {
          final bankName = item['bankName'] as String?;
          final logoURL = item['logoURL'] as String?;
          final schema = item['schema'] as String?;
          final packageName = item['package_name'] as String?;
          final webClientUrl = item['webClientUrl'] as String?;
          
          if (bankName == null) continue;
          
          mappedList.add(BankItem(
            bankName: bankName,
            logoURL: logoURL ?? '',
            schema: schema ?? '',
            packageName: packageName,
            webClientUrl: webClientUrl,
          ));
        }
        
        setState(() {
          _banks = mappedList;
          _isLoading = false;
        });
      } else {
        setState(() {
          _error = 'Ошибка загрузки: ${response.statusCode}';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Не удалось загрузить список банков\nПроверьте интернет';
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _statesMapNotifier.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkPaymentStatus() async {
    setState(() => _isCheckingPayment = true);
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => _isCheckingPayment = false);
    widget.onPaymentSuccess();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _openBank(BankItem bank) async {
    final String paymentPath = widget.paymentUrl.replaceAll(RegExp('https?://'), '');
    
    // Формируем URL для открытия банковского приложения
    String intentUrl;
    
    // Специальная обработка для популярных банков по названию
    final bankNameLower = bank.bankName.toLowerCase();
    
    if (bankNameLower.contains('сбер') || bank.schema == 'bank100000000111') {
      intentUrl = 'sberbank://pay?url=https://$paymentPath';
    } else if (bankNameLower.contains('т-банк') || bankNameLower.contains('тиньк')) {
      intentUrl = 'tbank://$paymentPath';
    } else if (bankNameLower.contains('втб')) {
      intentUrl = 'bank110000000005://$paymentPath';
    } else if (bankNameLower.contains('альфа')) {
      intentUrl = 'bank100000000008://$paymentPath';
    } else if (bank.schema.isNotEmpty) {
      intentUrl = '${bank.schema}://$paymentPath';
    } else {
      // Если схема не найдена, открываем в браузере
      await launchUrlString(widget.paymentUrl, mode: LaunchMode.externalApplication);
      _statesMapNotifier.value = {'wasRestarted': false, 'wasTransited': true};
      return;
    }
    
    try {
      final wasLaunched = await launchUrlString(
        intentUrl,
        mode: LaunchMode.externalApplication,
      );
      
      if (wasLaunched) {
        _statesMapNotifier.value = {
          'wasRestarted': false,
          'wasTransited': true,
        };
      } else if (bank.webClientUrl != null && bank.webClientUrl!.isNotEmpty) {
        // Fallback на веб-версию
        await launchUrlString(bank.webClientUrl!, mode: LaunchMode.externalApplication);
        _statesMapNotifier.value = {
          'wasRestarted': false,
          'wasTransited': true,
        };
      } else {
        // Последний fallback - просто открыть QR в браузере
        await launchUrlString(widget.paymentUrl, mode: LaunchMode.externalApplication);
        _statesMapNotifier.value = {
          'wasRestarted': false,
          'wasTransited': true,
        };
      }
    } catch (e) {
      if (!mounted) return;
      
      // Пробуем веб-версию
      if (bank.webClientUrl != null && bank.webClientUrl!.isNotEmpty) {
        await launchUrlString(bank.webClientUrl!, mode: LaunchMode.externalApplication);
      } else {
        await launchUrlString(widget.paymentUrl, mode: LaunchMode.externalApplication);
      }
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Открыт ${bank.bankName} в браузере'),
          duration: const Duration(seconds: 2),
        ),
      );
      _statesMapNotifier.value = {'wasRestarted': false, 'wasTransited': true};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Оплата через СБП'),
        backgroundColor: Colors.orange,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline, size: 64, color: Colors.red),
                        const SizedBox(height: 16),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 24),
                        ElevatedButton(
                          onPressed: _loadBanks,
                          child: const Text('Повторить'),
                        ),
                      ],
                    ),
                  ),
                )
              : _banks.isEmpty
                  ? const Center(child: Text('Список банков пуст'))
                  : ListView.builder(
                      itemCount: _banks.length,
                      padding: const EdgeInsets.all(16),
                      itemBuilder: (context, index) {
                        final bank = _banks[index];
                        return ListTile(
                          leading: bank.logoURL.isNotEmpty
                              ? Image.network(
                                  bank.logoURL,
                                  width: 40,
                                  height: 40,
                                  errorBuilder: (_, __, ___) => 
                                      const Icon(Icons.account_balance, size: 40),
                                )
                              : const Icon(Icons.account_balance, size: 40),
                          title: Text(bank.bankName),
                          trailing: const Icon(Icons.arrow_forward_ios),
                          onTap: () => _openBank(bank),
                        );
                      },
                    ),
    );
  }
}