import 'package:cradle_aegis_ai/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CradleAegis dashboard shell renders', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: CradleAegisApp()));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('CradleAegis AI'), findsOneWidget);
    expect(find.text('Clinical Distress'), findsOneWidget);
    expect(find.byIcon(Icons.monitor_heart_rounded), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
