import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/head_measurement_profile.dart';
import '../models/head_shape_profile.dart';

/// The person's saved fit: head shape from the quiz plus an optional size.
class FitProfile {
  const FitProfile({this.shape, this.measurement});

  final HeadShapeProfile? shape;
  final HeadMeasurementProfile? measurement;

  bool get isEmpty => shape == null && measurement == null;
}

/// Keeps the fit profile on the device so the quiz only has to be taken once.
class FitProfileStore {
  FitProfileStore._();

  static const _key = 'fit_profile_v1';

  /// Null until a profile has been saved. Screens listen to this.
  static final ValueNotifier<FitProfile?> current = ValueNotifier(null);

  static Future<FitProfile?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) {
        current.value = null;
        return null;
      }
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final profile = FitProfile(
        shape: HeadShapeProfile.fromTypeName(json['shape'] as String?),
        measurement: HeadMeasurementProfile.fromJson(json['measurement']),
      );
      current.value = profile.isEmpty ? null : profile;
    } catch (e) {
      debugPrint('Could not load fit profile: $e');
    }
    return current.value;
  }

  static Future<void> save({
    HeadShapeProfile? shape,
    HeadMeasurementProfile? measurement,
  }) async {
    final profile = FitProfile(shape: shape, measurement: measurement);
    current.value = profile.isEmpty ? null : profile;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (profile.isEmpty) {
        await prefs.remove(_key);
        return;
      }
      await prefs.setString(
        _key,
        jsonEncode({
          'shape': shape?.type.name,
          'measurement': measurement?.toJson(),
        }),
      );
    } catch (e) {
      debugPrint('Could not save fit profile: $e');
    }
  }

  static Future<void> clear() => save();
}
