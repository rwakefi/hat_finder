import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hat_finder/screens/app_shell.dart';
import 'package:hat_finder/screens/hat_input_screen.dart';
import 'package:hat_finder/screens/hat_results_screen.dart';
import 'package:hat_finder/screens/head_shape_screen.dart';
import 'package:hat_finder/screens/saved_hats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hat_finder/services/shopify_service.dart';

void main() {
  setUp(() {
    ShopifyService.clearCache();
    SharedPreferences.setMockInitialValues({});
  });

  Finder tab(String label) => find.ancestor(
        of: find.text(label),
        matching: find.byType(GestureDetector),
      );

  testWidgets('bottom bar has four tabs and Saved opens saved hats',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(home: AppShell()));
    await tester.pump();

    for (final label in ['Home', 'Find', 'Saved', 'Shop']) {
      expect(tab(label), findsOneWidget, reason: label);
    }
    expect(find.textContaining('Events /'), findsNothing);
    expect(find.text('Quiz'), findsNothing);

    await tester.tap(tab('Saved'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(SavedHatsScreen), findsOneWidget);
    expect(find.text('SAVED HATS'), findsOneWidget);
  });

  testWidgets(
      'Home keeps the fit quiz, hides My Fit and lists shape guides first',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(MaterialApp(home: AppShell()));
    await tester.pump();

    expect(find.text('FIND MY HAT'), findsOneWidget);
    expect(find.text('FIT QUIZ'), findsOneWidget);
    expect(find.text('MY FIT'), findsNothing);

    final crown = tester.getTopLeft(find.text('CROWN SHAPES')).dx;
    final brim = tester.getTopLeft(find.text('BRIM SHAPES')).dx;
    final measure = tester.getTopLeft(find.text('HOW TO MEASURE')).dx;
    expect(crown, lessThan(brim));
    expect(brim, lessThan(measure));

    await tester.ensureVisible(find.text('FIT QUIZ'));
    await tester.tap(find.text('FIT QUIZ'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(HeadShapeScreen), findsOneWidget);
    expect(tab('Home'), findsOneWidget);
  });

  testWidgets('Find Hats nav opens the wizard instead of bare results',
      (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(),
      ),
    );
    await tester.pump();

    final findTab = find.ancestor(
      of: find.text('Find'),
      matching: find.byType(GestureDetector),
    );
    expect(findTab, findsOneWidget);

    await tester.tap(findTab);
    await tester.pump();

    expect(find.byType(HatInputScreen), findsOneWidget);
    expect(find.byType(HatResultsScreen), findsNothing);
    expect(find.text('What kind of hat?'), findsOneWidget);
  });

  testWidgets('Home tab resets the hat finder wizard', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AppShell(),
      ),
    );
    await tester.pump();

    final findTab = find.ancestor(
      of: find.text('Find'),
      matching: find.byType(GestureDetector),
    );
    await tester.tap(findTab);
    await tester.pump();

    await tester.tap(find.text('Skip — any hat type'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Choose a crown shape.'), findsOneWidget);

    final homeTab = find.ancestor(
      of: find.text('Home'),
      matching: find.byType(GestureDetector),
    );
    await tester.tap(homeTab);
    await tester.pump();

    expect(find.textContaining('What kind of hat'), findsNothing);

    await tester.tap(findTab);
    await tester.pump();

    expect(find.text('What kind of hat?'), findsOneWidget);
    expect(find.text('Choose a crown shape.'), findsNothing);
  });
}
