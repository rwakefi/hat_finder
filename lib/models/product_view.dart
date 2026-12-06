import '../services/shopify_service.dart';
import '../utils/storefront_links.dart';
import 'hat.dart';

/// Read-only view over one Shopify product map, so screens do not each
/// re-implement price, variant and metafield parsing.
class ProductView {
  ProductView(this.raw);

  final dynamic raw;

  String get id => (raw['id'] ?? '').toString();
  String get title => (raw['title'] ?? 'Hat').toString();
  String get vendor => ShopifyService.vendorOf(raw);
  String get description => (raw['description'] ?? '').toString().trim();
  String? get url => StorefrontLinks.productUrlFor(raw);

  DateTime? get createdAt =>
      DateTime.tryParse((raw['createdAt'] ?? '').toString());

  bool get isBestSeller => ShopifyService.isBestSellerProduct(raw);

  List<String> get imageUrls {
    final urls = <String>[];
    for (final edge in raw['images']?['edges'] as List<dynamic>? ?? []) {
      final url = edge?['node']?['url']?.toString();
      if (url != null && url.isNotEmpty && !urls.contains(url)) urls.add(url);
    }
    final featured = raw['featuredImage']?['url']?.toString();
    if (urls.isEmpty && featured != null && featured.isNotEmpty) {
      urls.add(featured);
    }
    return urls;
  }

  String? get primaryImageUrl => imageUrls.isEmpty ? null : imageUrls.first;

  late final List<VariantView> variants = [
    for (final edge in raw['variants']?['edges'] as List<dynamic>? ?? [])
      if (edge?['node'] != null) VariantView(edge['node']),
  ];

  Iterable<VariantView> get availableVariants =>
      variants.where((v) => v.available);

  /// Lowest price among in-stock variants, or any variant when sold out.
  double? get minPrice => _extreme((a, b) => a < b);
  double? get maxPrice => _extreme((a, b) => a > b);

  double? _extreme(bool Function(double a, double b) better) {
    final pool = availableVariants.isNotEmpty ? availableVariants : variants;
    double? result;
    for (final v in pool) {
      final p = v.price;
      if (p == null) continue;
      if (result == null || better(p, result)) result = p;
    }
    return result;
  }

  /// "$155.00" or "From $155.00".
  String get priceLabel {
    final lo = minPrice;
    if (lo == null) return '';
    final hi = maxPrice;
    final text = '\$${lo.toStringAsFixed(2)}';
    return hi != null && hi - lo > 0.005 ? 'From $text' : text;
  }

  bool get inStock => availableVariants.isNotEmpty;

  /// Distinct values of an option ("Color", "Size") in catalog order.
  List<String> optionValues(String name) {
    final values = <String>[];
    for (final v in variants) {
      final value = v.option(name);
      if (value != null && !values.contains(value)) values.add(value);
    }
    return values;
  }

  List<String> get colors => optionValues('color');

  List<String> get sizes =>
      optionValues('size').where(ShopifyService.isHatHeadSize).toList()
        ..sort(ShopifyService.compareHatSizes);

  /// Whether a size (optionally within one colour) can be bought now.
  bool isAvailable({String? color, String? size}) => variants.any(
        (v) =>
            v.available &&
            (color == null || v.option('color') == color) &&
            (size == null || v.option('size') == size),
      );

  VariantView? variantFor({String? color, String? size}) {
    VariantView? fallback;
    for (final v in variants) {
      if (color != null && v.option('color') != color) continue;
      if (size != null && v.option('size') != size) continue;
      if (v.available) return v;
      fallback ??= v;
    }
    return fallback;
  }

  String _meta(String key) => ShopifyService.parseMetafieldValue(raw[key]);

  String get hatType => _meta('feltStrawOrBallcap');
  String get crownShape => _meta('crownShape');
  String get brimShape => _meta('brimShape');
  String get crownHeight => _inches('crownHeight');
  String get brimWidth => _inches('brimWidth');

  String _inches(String key) {
    final value = _meta(key);
    if (value.isEmpty || value.toLowerCase().contains('inch')) return value;
    final parsed = double.tryParse(value);
    return parsed == null ? value : formatMeasurement(parsed);
  }

  /// Label/value rows for the spec table, skipping anything not set.
  List<(String, String)> get specs => [
        if (hatType.isNotEmpty) ('Type', hatType),
        if (crownShape.isNotEmpty) ('Crown', crownShape),
        if (crownHeight.isNotEmpty) ('Crown height', crownHeight),
        if (brimShape.isNotEmpty) ('Brim', brimShape),
        if (brimWidth.isNotEmpty) ('Brim width', brimWidth),
      ];

  /// Lower-cased text the search box matches against.
  late final String searchText = [
    title,
    vendor,
    hatType,
    crownShape,
    brimShape,
    ...colors,
  ].join(' ').toLowerCase();
}

class VariantView {
  VariantView(this.raw);

  final dynamic raw;

  String get id => (raw['id'] ?? '').toString();

  bool get available => raw['availableForSale'] != false;

  double? get price => _amount(raw['price']);
  double? get compareAtPrice => _amount(raw['compareAtPrice']);

  static double? _amount(dynamic value) {
    if (value is String) return double.tryParse(value);
    if (value is Map && value['amount'] != null) {
      return double.tryParse(value['amount'].toString());
    }
    return null;
  }

  String? option(String name) {
    final target = name.toLowerCase();
    for (final opt in raw['selectedOptions'] as List<dynamic>? ?? []) {
      if (opt['name'].toString().toLowerCase() == target) {
        final value = opt['value'].toString().trim();
        return value.isEmpty ? null : value;
      }
    }
    return null;
  }
}

/// Card-sized name for the long combined labels Shopify stores:
/// "Brick/Rounded Brick/Minnick/CHL" becomes "Brick",
/// "J (George Strait, Medium Curved)" becomes "J (George Strait)".
String shortShapeLabel(String label) {
  final trimmed = label.trim();
  if (trimmed.isEmpty) return trimmed;

  final paren = RegExp(r'^([^()]+?)\s*\(([^()]*)\)\s*$').firstMatch(trimmed);
  if (paren != null) {
    final head = paren.group(1)!.trim();
    final first = paren.group(2)!.split(',').first.trim();
    return first.isEmpty ? head : '$head ($first)';
  }

  if (trimmed.contains('/')) return trimmed.split('/').first.trim();
  return trimmed;
}
