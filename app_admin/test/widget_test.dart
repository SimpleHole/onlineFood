import 'package:app_admin/main.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Shows the staff login when there is no session', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});

    await tester.pumpWidget(const AdminApp());
    await tester.pumpAndSettle();

    expect(find.text('Столовая'), findsOneWidget);
    expect(find.text('Панель управления'), findsOneWidget);
  });
}
