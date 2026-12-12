// test_print.dart
import 'dart:io';
import 'dart:convert';

void main() async {
  print('🖨️ ТЕСТ ПЕЧАТИ НА ПРИНТЕРЕ');
  print('=' * 50);
  
  // 1. Проверяем доступные принтеры
  await checkPrinters();
  
  // 2. Пробуем напечатать простой текст
  await printSimpleText();
}

Future<void> checkPrinters() async {
  print('\n📋 СПИСОК ДОСТУПНЫХ ПРИНТЕРОВ:');
  
  try {
    // Получаем список всех принтеров
    final result = await Process.run(
      'powershell',
      [
        '-Command',
        'Get-CimInstance -Class Win32_Printer | Select-Object Name, Default | Format-Table -AutoSize'
      ],
      runInShell: true,
    );
    
    if (result.exitCode == 0) {
      print(result.stdout);
    } else {
      print('Ошибка: ${result.stderr}');
    }
  } catch (e) {
    print('Ошибка при получении списка принтеров: $e');
  }
}

Future<void> printSimpleText() async {
  print('\n📄 ПРОБУЕМ НАПЕЧАТАТЬ ТЕКСТ:');
  
  File? tempFile;
  try {
    // Создаем временный файл
    tempFile = File('${Directory.systemTemp.path}/test_print_${DateTime.now().millisecondsSinceEpoch}.txt');
    
    // Простой текст для печати
    final text = '''
    
    ================================
           ТЕСТОВАЯ ПЕЧАТЬ
    ================================
    
    Время: ${DateTime.now()}
    
    Если вы видите этот текст,
    значит принтер работает!
    
    ================================
    
    ''';
    
    await tempFile.writeAsString(text, encoding: utf8);
    print('✅ Создан файл: ${tempFile.path}');
    
    // Получаем имя принтера по умолчанию
    String printerName = await getDefaultPrinter();
    print('🖨️ Принтер: "$printerName"');
    
    // Пробуем разные способы печати
    
    // Способ 1: Через командную строку
    print('\nСпособ 1: Печать через командную строку...');
    try {
      final result1 = await Process.run(
        'cmd',
        ['/c', 'print /D:"$printerName" "${tempFile.path}"'],
        runInShell: true,
      );
      
      if (result1.exitCode == 0) {
        print('✅ Команда print выполнена успешно');
      } else {
        print('❌ Ошибка: ${result1.stderr}');
      }
    } catch (e) {
      print('❌ Ошибка способа 1: $e');
    }
    
    // Способ 2: Через PowerShell
    print('\nСпособ 2: Печать через PowerShell...');
    try {
      final result2 = await Process.run(
        'powershell',
        [
          '-Command',
          'Get-Content "${tempFile.path}" | Out-Printer -Name "$printerName"'
        ],
        runInShell: true,
      );
      
      if (result2.exitCode == 0) {
        print('✅ PowerShell команда выполнена успешно');
      } else {
        print('❌ Ошибка: ${result2.stderr}');
      }
    } catch (e) {
      print('❌ Ошибка способа 2: $e');
    }
    
    // Способ 3: Копирование файла
    print('\nСпособ 3: Копирование файла на принтер...');
    try {
      final result3 = await Process.run(
        'cmd',
        ['/c', 'copy "${tempFile.path}" "\\\\localhost\\$printerName"'],
        runInShell: true,
      );
      
      if (result3.exitCode == 0) {
        print('✅ Копирование выполнено успешно');
      } else {
        print('❌ Ошибка: ${result3.stderr}');
      }
    } catch (e) {
      print('❌ Ошибка способа 3: $e');
    }
    
    print('\n📌 Проверьте:');
    print('1. Включен ли принтер?');
    print('2. Есть ли бумага?');
    print('3. Не горит ли ошибка на принтере?');
    print('4. Правильно ли выбран принтер в системе?');
    
  } catch (e) {
    print('❌ Ошибка: $e');
  } finally {
    // Удаляем временный файл через 10 секунд
    if (tempFile != null) {
      Future.delayed(const Duration(seconds: 10), () {
        if (tempFile!.existsSync()) {
          tempFile.deleteSync();
          print('\n🧹 Временный файл удален');
        }
      });
    }
  }
}

Future<String> getDefaultPrinter() async {
  try {
    final result = await Process.run(
      'powershell',
      [
        '-Command',
        '(Get-CimInstance -Class Win32_Printer -Filter "Default = TRUE").Name'
      ],
      runInShell: true,
    );
    
    if (result.exitCode == 0) {
      String printerName = result.stdout.toString().trim();
      if (printerName.isNotEmpty) {
        return printerName;
      }
    }
  } catch (e) {
    print('Ошибка получения принтера: $e');
  }
  
  return 'Generic / Text Only';
}