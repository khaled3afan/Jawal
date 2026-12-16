import 'package:flutter_test/flutter_test.dart';
import 'package:jawal_syria/app.dart';

void main() {
  testWidgets('shows the Arabic home screen and navigation',
      (tester) async {
    await tester.pumpWidget(const JawalApp());

    expect(find.text('جوال سوريا'), findsOneWidget);
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('الأقسام'), findsOneWidget);
    expect(find.text('المتاجر'), findsOneWidget);
    expect(find.text('حسابي'), findsOneWidget);
  });
}
