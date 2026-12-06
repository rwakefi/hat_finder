import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hat_finder/models/head_measurement_profile.dart';
import 'package:hat_finder/models/product_view.dart';
import 'package:hat_finder/screens/product_detail_screen.dart';
import 'package:hat_finder/screens/saved_hats_screen.dart';
import 'package:hat_finder/services/favorites_store.dart';
import 'package:hat_finder/services/fit_profile_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _variant(
  String id,
  String color,
  String size,
  String price, {
  bool available = true,
}) =>
    {
      'node': {
        'id': 'gid://shopify/ProductVariant/$id',
        'price': {'amount': price, 'currencyCode': 'USD'},
        'availableForSale': available,
        'selectedOptions': [
          {'name': 'Color', 'value': color},
          {'name': 'Size', 'value': size},
        ],
      },
    };

Map<String, dynamic> _product() => {
      'id': 'gid://shopify/Product/1',
      'title': 'Stetson Corral 4X',
      'vendor': 'Stetson',
      'handle': 'stetson-corral-4x',
      'description': 'A classic 4X felt.',
      'createdAt': '2026-05-01T00:00:00Z',
      'images': {'edges': []},
      'variants': {
        'edges': [
          _variant('11', 'Black', '7', '169.99'),
          _variant('12', 'Black', '7 1/4', '169.99', available: false),
          _variant('13', 'Silverbelly', '7 1/4', '189.99'),
          _variant('14', 'Silverbelly', '7 1/2', '189.99'),
        ],
      },
      'feltStrawOrBallcap': {'value': '["Felt"]'},
      'crownShape': {'value': '["Cattleman\'s"]'},
      'brimShape': {'value': '["J (George Strait, Medium Curved)"]'},
      'crownHeight': {'value': '4.25'},
    };

void main() {
  group('ProductView', () {
    final view = ProductView(_product());

    test('prices come from in-stock variants', () {
      expect(view.minPrice, 169.99);
      expect(view.maxPrice, 189.99);
      expect(view.priceLabel, r'From $169.99');
    });

    test('options, sizes and availability', () {
      expect(view.colors, ['Black', 'Silverbelly']);
      expect(view.sizes, ['7', '7 1/4', '7 1/2']);
      expect(view.isAvailable(color: 'Black', size: '7 1/4'), isFalse);
      expect(view.isAvailable(color: 'Silverbelly', size: '7 1/4'), isTrue);
      expect(view.isAvailable(size: '7 1/4'), isTrue);
      expect(
        view.variantFor(color: 'Silverbelly', size: '7 1/4')!.id,
        endsWith('/13'),
      );
    });

    test('specs skip unset fields and format inches', () {
      expect(view.specs, [
        ('Type', 'Felt'),
        ('Crown', "Cattleman's"),
        ('Crown height', '4 1/4 In.'),
        ('Brim', 'J (George Strait, Medium Curved)'),
      ]);
      expect(
          view.url, 'https://moonridgecompany.com/products/stetson-corral-4x');
      expect(view.searchText, contains('silverbelly'));
    });
  });

  test('short shape labels for cards', () {
    expect(shortShapeLabel('Brick/Rounded Brick/Minnick/CHL'), 'Brick');
    expect(
      shortShapeLabel('J (George Strait, Medium Curved)'),
      'J (George Strait)',
    );
    expect(shortShapeLabel('RD (Round)'), 'RD (Round)');
    expect(shortShapeLabel("Cattleman's"), "Cattleman's");
    expect(shortShapeLabel(''), '');
  });

  group('favorites', () {
    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      FavoritesStore.resetForTest();
    });

    test('toggle saves, survives a reload, and removes', () async {
      final view = ProductView(_product());
      expect(await FavoritesStore.toggle(view), isTrue);
      expect(FavoritesStore.isSaved(view.id), isTrue);

      FavoritesStore.resetForTest();
      final loaded = await FavoritesStore.load();
      expect(loaded.single.title, 'Stetson Corral 4X');
      expect(loaded.single.price, r'From $169.99');

      expect(await FavoritesStore.toggle(view), isFalse);
      expect(FavoritesStore.saved.value, isEmpty);
    });

    test('reads bookmarks written by the earlier storage format', () async {
      SharedPreferences.setMockInitialValues({
        'saved_hats':
            '[{"name":"Old Hat","brand":"Resistol","price":"\$120","url":"https://example.com/old"}]',
      });
      final loaded = await FavoritesStore.load(force: true);
      expect(loaded.single.title, 'Old Hat');
      expect(loaded.single.id, 'https://example.com/old');
    });
  });

  group('screens', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FavoritesStore.resetForTest();
      FitProfileStore.current.value = null;
    });

    testWidgets('product page picks my size, blocks sold-out options and saves',
        (tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      FitProfileStore.current.value = const FitProfile(
        measurement: HeadMeasurementProfile(circumferenceCm: 58),
      );

      await tester.pumpWidget(
        MaterialApp(home: ProductDetailScreen(product: _product())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Stetson Corral 4X'), findsOneWidget);
      expect(find.text('STETSON'), findsOneWidget);
      // Black 7 1/4 is sold out, so no size is chosen yet.
      expect(find.text('CHOOSE A SIZE'), findsOneWidget);
      expect(find.text('Your size is about 7 1/4 (L).'), findsOneWidget);

      await tester.tap(find.text('Silverbelly'));
      await tester.pumpAndSettle();
      // Silverbelly has 7 1/4 in stock, which is my size.
      expect(find.text('SIZE: 7 1/4'), findsOneWidget);
      expect(find.text('BUY AT MOON RIDGE'), findsOneWidget);
      expect(find.text(r'$189.99'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.favorite_border_rounded));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      expect(FavoritesStore.saved.value.single.title, 'Stetson Corral 4X');
    });

    testWidgets('saved hats screen lists hats and removes them',
        (tester) async {
      await tester
          .runAsync(() => FavoritesStore.toggle(ProductView(_product())));

      await tester.pumpWidget(const MaterialApp(home: SavedHatsScreen()));
      await tester.pumpAndSettle();
      expect(find.text('Stetson Corral 4X'), findsOneWidget);

      await tester.tap(find.byTooltip('Remove from saved hats'));
      await tester.pumpAndSettle();
      expect(find.text('No saved hats yet'), findsOneWidget);
    });
  });
}
