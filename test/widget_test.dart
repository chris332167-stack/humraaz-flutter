import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:humraaz_flutter/main.dart';

void main() {
  testWidgets('Humraaz sign-in screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: HumraazApp()));

    expect(find.text('A sincere connection,\nrooted in what matters.'), findsOneWidget);
    expect(find.text('Continue with email'), findsOneWidget);
  });
}
