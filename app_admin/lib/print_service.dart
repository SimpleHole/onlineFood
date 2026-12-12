import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class PrintService {
  static Future<bool> printOrderCheck(Map<String, dynamic> order) async {
    try {
      final doc = pw.Document();
      final font = await PdfGoogleFonts.robotoRegular();
      final boldFont = await PdfGoogleFonts.robotoBold();

      // --- НАСТРОЙКА КАСТОМНОГО ФОРМАТА 2x4 дюйма ---
      // 1 дюйм = 72 пункта (points)
      const double inch = 72.0;
      final customFormat = PdfPageFormat(
        2.0 * inch, // Ширина (прибл. 50.8 мм)
        double.infinity, // Высота (прибл. 101.6 мм)
        marginAll: 8.0, // Минимальные отступы
      );

      doc.addPage(
        pw.Page(
          pageFormat: customFormat,
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Center(
                  child: pw.Text('ЗАКАЗ #${order['orderId']}', 
                      style: pw.TextStyle(font: boldFont, fontSize: 12)),
                ),
                pw.Divider(thickness: 0.5),
                
                // Список товаров
                ... (order['items'] as List).map((item) {
                  return pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 1),
                    child: pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start, // Выравнивание по верхней линии
                      children: [
                            pw.Text('${item['name']}', 
                                style: pw.TextStyle(font: font, fontSize: 10)),
                            pw.SizedBox(width: 7), // Небольшой отступ между количеством и именем
                            if (item['description']?.toString().isNotEmpty ?? false)
                              pw.Text('${item['description']}', 
                                  style: pw.TextStyle(font: font, fontSize: 7, fontStyle: pw.FontStyle.italic)),
                              pw.SizedBox(width: 7),
                        // Колонка с именем и описанием
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                                // Количество теперь стоит ПЕРВЫМ (или вторым, как вам удобнее)
                            pw.SizedBox(width: 7), // Небольшой отступ между количеством и именем
                            pw.Text('x${item['quantity']} ', 
                                style: pw.TextStyle(font: boldFont, fontSize: 10)),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ],
            );
          },
        ),
      );

      // --- АВТОМАТИЧЕСКАЯ ПЕЧАТЬ БЕЗ ДИАЛОГОВЫХ ОКОН ---
      
      // Ищем принтер по умолчанию
      final printers = await Printing.listPrinters();
      if (printers.isEmpty) {
        print("Принтеры не найдены в системе");
        return false;
      }

      // Выбираем принтер, который помечен в Windows как "Default"
      final defaultPrinter = printers.firstWhere(
        (p) => p.isDefault,
        orElse: () => printers.first,
      );

      // Печатаем напрямую (directPrint может называться directPrint или directPrint)
      // В новых версиях printing используется именно этот вызов для "тихой" печати:
      await Printing.directPrintPdf(
        printer: defaultPrinter,
        onLayout: (PdfPageFormat format) => doc.save(),
      );
      
      return true;
    } catch (e) {
      print('Ошибка PDF печати: $e');
      // Если directPrint всё еще выдает ошибку, используем альтернативу:
      /*
      await Printing.layoutPdf(
        onLayout: (format) => doc.save(),
        usePrinterSettings: true, // Пытается использовать настройки принтера
      );
      */
      return false;
    }
  }
}