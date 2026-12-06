import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hat_finder/models/head_measurement_profile.dart';
import 'package:hat_finder/models/head_shape_profile.dart';
import 'package:hat_finder/screens/hat_results_screen.dart';
import 'package:hat_finder/services/shopify_service.dart';

Map<String, dynamic> _hat(String id, String crown, String size) => {
      'id': id,
      'title': 'Hat $id',
      'vendor': 'Stetson',
      'totalInventory': 5,
      'images': {'edges': []},
      'variants': {
        'pageInfo': {'hasNextPage': false, 'endCursor': null},
        'edges': [
          {
            'node': {
              'id': '$id-v',
              'price': {'amount': '100.0', 'currencyCode': 'USD'},
              'availableForSale': true,
              'selectedOptions': [
                {'name': 'Size', 'value': size},
              ],
            },
          },
        ],
      },
      'metafields': [
        {'key': 'felt_straw_or_ballcap', 'value': 'Felt'},
        {'key': 'crown_shape', 'value': '["$crown"]'},
      ],
    };

void main() {
  setUp(() {
    ShopifyService.clearCache();
    ShopifyService.storefrontTransportOverride = (query, variables) async => {
          'data': {
            'products': {
              'pageInfo': {'hasNextPage': false, 'endCursor': null},
              'edges': [
                {'node': _hat('A', "Cattleman's", '7 1/4')},
                {'node': _hat('B', 'Gambler/Telescope/Buckaroo', '7')},
                {'node': _hat('C', 'Gambler/Telescope/Buckaroo', 'Large')},
              ],
            },
          },
        };
  });
  tearDown(() => ShopifyService.storefrontTransportOverride = null);

  testWidgets('results open on my size and rank crowns that suit my fit',
      (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // The catalog parses on a background isolate, which needs real time.
    await tester.runAsync(ShopifyService.fetchFullProducts);

    await tester.pumpWidget(
      const MaterialApp(
        home: HatResultsScreen(
          hatType: 'Felt',
          headShapeProfile: HeadShapeProfile.longOval,
          headMeasurementProfile: HeadMeasurementProfile(circumferenceCm: 58),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 58 cm is 7 1/4, which is also a Large.
    expect(find.text('My size 7 1/4'), findsOneWidget);
    expect(find.text('Hat A'), findsOneWidget);
    expect(find.text('Hat C'), findsOneWidget);
    expect(find.text('Hat B'), findsNothing, reason: 'size 7 does not fit');

    // Long Oval favours the Gambler crown, so C leads and carries the badge.
    expect(find.text('GOOD FIT'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Hat C')).dx,
      lessThan(tester.getTopLeft(find.text('Hat A')).dx),
    );

    await tester.tap(find.text('All').first);
    await tester.pumpAndSettle();
    expect(find.text('Hat B'), findsOneWidget);

    // Search narrows what is on screen; clearing brings it back.
    await tester.enterText(find.byType(TextField), 'hat b');
    await tester.pumpAndSettle();
    expect(find.text('Hat B'), findsOneWidget);
    expect(find.text('Hat A'), findsNothing);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Nothing here matches "zzz".'), findsOneWidget);
    await tester.tap(find.text('Clear search and price'));
    await tester.pumpAndSettle();
    expect(find.text('Hat A'), findsOneWidget);

    // Tapping a card opens the in-app product page.
    await tester.tap(find.text('VIEW HAT').first);
    await tester.pumpAndSettle();
    expect(find.text('BUY AT MOON RIDGE'), findsOneWidget);
  });

  testWidgets('no size chip without a measurement', (tester) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // The catalog parses on a background isolate, which needs real time.
    await tester.runAsync(ShopifyService.fetchFullProducts);

    await tester.pumpWidget(
      const MaterialApp(home: HatResultsScreen(hatType: 'Felt')),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('My size'), findsNothing);
    expect(find.text('GOOD FIT'), findsNothing);
    expect(find.text('Hat B'), findsOneWidget);
  });
}
