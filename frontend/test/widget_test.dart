import 'package:flutter_test/flutter_test.dart';

import 'package:cataract_detection/main.dart';

void main() {
  testWidgets('App builds home screen', (WidgetTester tester) async {
    await tester.pumpWidget(const CataractApp());
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Deteksi Dini Katarak'), findsWidgets);
    expect(find.text('Pilih Gambar'), findsWidgets);
  });
}
