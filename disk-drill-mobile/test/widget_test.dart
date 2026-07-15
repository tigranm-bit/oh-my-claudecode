// Smoke test: the app boots to the onboarding screen without throwing.
//
// This verifies the widget tree, router, and Riverpod wiring construct
// correctly. It does not touch platform channels (permission requests are
// button-triggered, not called on build), so it runs on the Flutter test VM.
//
// Onboarding is a lazy ListView, so the surface is sized tall enough for the
// bottom CTAs to be built and thus findable.

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snap_rescue/main.dart';

void main() {
  testWidgets('boots to onboarding with the app title and CTAs',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: SnapRescueApp()));
    await tester.pump();

    // App identity + honest tagline are shown on the onboarding screen.
    expect(find.text('SnapRescue'), findsWidgets);
    expect(find.text('Find your own lost photos & videos'), findsOneWidget);

    // The two documented entry paths are present.
    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('Continue with limited access'), findsOneWidget);
  });
}
