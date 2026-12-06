import 'hat_size.dart';

enum HeadMeasurementSource {
  manual,
}

class HeadMeasurementProfile {
  const HeadMeasurementProfile({
    this.circumferenceCm,
    this.knownHatSize,
    this.source = HeadMeasurementSource.manual,
  });

  final double? circumferenceCm;
  final String? knownHatSize;
  final HeadMeasurementSource source;

  double? get circumferenceInches {
    final cm = circumferenceCm;
    if (cm == null) return null;
    return cm / 2.54;
  }

  /// Best guess at a US hat size: a size the person already knows wins over
  /// one worked out from the tape measure.
  HatSizeEstimate? get sizeEstimate =>
      hatSizeFromKnownSize(knownHatSize) ??
      hatSizeForCircumferenceCm(circumferenceCm);

  Map<String, dynamic> toJson() => {
        'circumferenceCm': circumferenceCm,
        'knownHatSize': knownHatSize,
      };

  static HeadMeasurementProfile? fromJson(dynamic json) {
    if (json is! Map) return null;
    final cm = json['circumferenceCm'];
    final profile = HeadMeasurementProfile(
      circumferenceCm: cm is num ? cm.toDouble() : null,
      knownHatSize: json['knownHatSize'] as String?,
    );
    return profile.hasMeasurement ? profile : null;
  }

  bool get hasMeasurement =>
      circumferenceCm != null || (knownHatSize?.trim().isNotEmpty ?? false);

  String get shortLabel {
    final size = knownHatSize?.trim();
    if (size != null && size.isNotEmpty) {
      return 'Known size $size';
    }

    final cm = circumferenceCm;
    final inches = circumferenceInches;
    if (cm != null && inches != null) {
      final estimate = sizeEstimate;
      final base =
          '${cm.toStringAsFixed(1)} cm / ${inches.toStringAsFixed(1)} in';
      return estimate == null ? base : '$base, about size ${estimate.label}';
    }

    return 'Manual measurement added';
  }

  String get guidance {
    final size = knownHatSize?.trim();
    final cm = circumferenceCm;

    if (size != null && size.isNotEmpty && cm != null) {
      return 'Use this known hat size and circumference as a starting point, then confirm comfort in the exact style.';
    }

    if (size != null && size.isNotEmpty) {
      return 'Use this known hat size as a starting point, then confirm comfort in the exact style.';
    }

    return 'Use this circumference as a starting point, then confirm comfort in the exact style.';
  }
}
