import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/product_view.dart';

/// One saved hat. Enough is stored to draw the Saved list with no network.
class SavedHat {
  const SavedHat({
    required this.id,
    required this.title,
    this.vendor,
    this.price,
    this.imageUrl,
    this.url,
    this.savedAt,
  });

  final String id;
  final String title;
  final String? vendor;
  final String? price;
  final String? imageUrl;
  final String? url;
  final DateTime? savedAt;

  factory SavedHat.fromProduct(ProductView product) => SavedHat(
        id: product.id,
        title: product.title,
        vendor: product.vendor,
        price: product.priceLabel,
        imageUrl: product.primaryImageUrl,
        url: product.url,
        savedAt: DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': title,
        'brand': vendor,
        'price': price,
        'image': imageUrl,
        'url': url,
        'created_at': savedAt?.toIso8601String(),
      };

  static SavedHat? fromJson(dynamic json) {
    if (json is! Map) return null;
    final id = json['id']?.toString() ?? json['url']?.toString() ?? '';
    final title = json['name']?.toString() ?? '';
    if (id.isEmpty || title.isEmpty) return null;
    return SavedHat(
      id: id,
      title: title,
      vendor: json['brand']?.toString(),
      price: json['price']?.toString(),
      imageUrl: json['image']?.toString(),
      url: json['url']?.toString(),
      savedAt: DateTime.tryParse(json['created_at']?.toString() ?? ''),
    );
  }
}

/// Hats the person has hearted, kept on the device, newest first.
class FavoritesStore {
  FavoritesStore._();

  /// Same key the earlier bookmark storage used, so nothing is lost.
  static const _key = 'saved_hats';
  static const _max = 100;

  static final ValueNotifier<List<SavedHat>> saved = ValueNotifier(const []);
  static bool _loaded = false;

  static bool isSaved(String id) => saved.value.any((hat) => hat.id == id);

  static Future<List<SavedHat>> load({bool force = false}) async {
    if (_loaded && !force) return saved.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      final decoded = raw == null || raw.isEmpty ? [] : jsonDecode(raw);
      saved.value = [
        if (decoded is List)
          for (final entry in decoded)
            if (SavedHat.fromJson(entry) case final hat?) hat,
      ];
    } catch (e) {
      debugPrint('Could not load saved hats: $e');
      saved.value = const [];
    }
    _loaded = true;
    return saved.value;
  }

  /// Saves or removes the hat. Returns true when it is now saved.
  static Future<bool> toggle(ProductView product) async {
    await load();
    final wasSaved = isSaved(product.id);
    final next = saved.value.where((hat) => hat.id != product.id).toList();
    if (!wasSaved) next.insert(0, SavedHat.fromProduct(product));
    await _write(next.take(_max).toList());
    return !wasSaved;
  }

  static Future<void> remove(String id) async {
    await load();
    await _write(saved.value.where((hat) => hat.id != id).toList());
  }

  static Future<void> _write(List<SavedHat> hats) async {
    saved.value = hats;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode(hats.map((hat) => hat.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('Could not save hats: $e');
    }
  }

  @visibleForTesting
  static void resetForTest() {
    _loaded = false;
    saved.value = const [];
  }
}
