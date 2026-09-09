import 'package:flutter_test/flutter_test.dart';

import 'package:sakaluto/main.dart';

void main() {
  testWidgets('home navigates to app information', (tester) async {
    await tester.pumpWidget(const SakaLutoApp());

    expect(find.text('SakaLuto foundation is ready.'), findsOneWidget);

    await tester.tap(find.text('App information'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Configured API base URL:'), findsOneWidget);
  });
}
