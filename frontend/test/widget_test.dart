import 'package:flutter_test/flutter_test.dart';

import 'package:sakaluto/main.dart';

void main() {
  testWidgets('home navigates to app information', (tester) async {
    await tester.pumpWidget(const SakaLutoApp());

    expect(find.text('Welcome to SakaLuto'), findsOneWidget);
    expect(find.text('Scan Ingredients'), findsOneWidget);

    await tester.tap(find.text('App Information'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Configured API base URL:'), findsOneWidget);
  });

  testWidgets('home navigates to scan ingredients screen', (tester) async {
    await tester.pumpWidget(const SakaLutoApp());

    await tester.tap(find.text('Scan Ingredients'));
    await tester.pumpAndSettle();

    expect(find.text('Scan Ingredients'), findsOneWidget);
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Choose from Gallery'), findsOneWidget);
  });
}
