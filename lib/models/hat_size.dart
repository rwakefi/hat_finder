/// Turns a head measurement or a known size into a US hat size, and decides
/// whether a Shopify size label ("7 1/8", "Large", "One Size") would fit.
library;

class HatSizeEstimate {
  const HatSizeEstimate({required this.eighths, this.circumferenceCm});

  /// US size counted in eighths: 7 1/8 is 57.
  final int eighths;

  /// The measurement the size came from, when there was one.
  final double? circumferenceCm;

  double get value => eighths / 8;

  /// "7 1/8"
  String get usSize {
    final whole = eighths ~/ 8;
    final rem = eighths % 8;
    return switch (rem) {
      0 => '$whole',
      2 => '$whole 1/4',
      4 => '$whole 1/2',
      6 => '$whole 3/4',
      _ => '$whole $rem/8',
    };
  }

  /// Letter size most makers use for this US size.
  String get letter {
    if (eighths <= 53) return 'XS'; // up to 6 5/8
    if (eighths <= 55) return 'S'; // 6 3/4, 6 7/8
    if (eighths <= 57) return 'M'; // 7, 7 1/8
    if (eighths <= 59) return 'L'; // 7 1/4, 7 3/8
    if (eighths <= 61) return 'XL'; // 7 1/2, 7 5/8
    return 'XXL';
  }

  /// "7 1/8 (M)"
  String get label => '$usSize ($letter)';

  /// Circumference this size is made for, in cm.
  double get nominalCm => circumferenceCm ?? value * 3.141592653589793 * 2.54;

  /// Whether a catalog size label would fit this head. Handles the labels
  /// the store really uses: "7 1/8", "Large", "S-M", "L/XL", "One size",
  /// "Medium/Large [58cm]".
  bool matchesSizeLabel(String raw) {
    final label = raw.trim().toLowerCase();
    if (label.isEmpty) return false;
    if (_isOneSize(label)) return true;

    // A stated circumference is more exact than the letter beside it.
    final cm = _bracketCm.firstMatch(label);
    if (cm != null) {
      final made = double.parse(cm.group(1)!);
      final head = nominalCm;
      return head >= made - 1 && head < made + 1.5;
    }

    // Dual labels such as "S-M" or "L/XL" fit either letter.
    final family = _letterFamily(label);
    if (family != null) return family.contains(letter);

    final numeric = _parseEighths(label);
    return numeric != null && numeric == eighths;
  }
}

/// True for any size label this file can interpret as a hat size.
bool isRecognisedHatSizeLabel(String raw) {
  final label = raw.trim().toLowerCase();
  if (label.isEmpty) return false;
  if (_isOneSize(label) || _bracketCm.hasMatch(label)) return true;
  if (_letterFamily(label) != null) return true;
  final numeric = _parseEighths(label);
  return numeric != null && numeric >= 48 && numeric <= 68;
}

/// Numeric hat size in eighths ("7 3/8" is 59), or null for letter sizes.
int? hatSizeEighths(String raw) => _parseEighths(raw.trim().toLowerCase());

final _bracketCm = RegExp(r'[\[(]\s*(\d{2}(?:\.\d)?)\s*cm\s*[\])]');

const double _minCm = 48;
const double _maxCm = 68;

/// US hat size is the head's diameter in inches: circumference / pi, rounded
/// to the nearest eighth. 57 cm gives 7 1/8.
HatSizeEstimate? hatSizeForCircumferenceCm(double? cm) {
  if (cm == null || cm < _minCm || cm > _maxCm) return null;
  final diameterInches = cm / 2.54 / 3.141592653589793;
  return HatSizeEstimate(
    eighths: (diameterInches * 8).round(),
    circumferenceCm: cm,
  );
}

/// Reads what people type for a size they already know: "7 1/4", "7.25",
/// "7-1/4", "L", "large".
HatSizeEstimate? hatSizeFromKnownSize(String? raw) {
  final label = raw?.trim().toLowerCase() ?? '';
  if (label.isEmpty) return null;

  final family = _letterFamily(label);
  if (family != null) {
    if (family.length != 1) return null;
    return switch (family.single) {
      'XS' => const HatSizeEstimate(eighths: 53),
      'S' => const HatSizeEstimate(eighths: 55),
      'M' => const HatSizeEstimate(eighths: 57),
      'L' => const HatSizeEstimate(eighths: 59),
      'XL' => const HatSizeEstimate(eighths: 61),
      'XXL' => const HatSizeEstimate(eighths: 63),
      _ => null,
    };
  }

  final numeric = _parseEighths(label);
  // Accept 6 through 8 1/2.
  if (numeric == null || numeric < 48 || numeric > 68) {
    return null;
  }
  return HatSizeEstimate(eighths: numeric);
}

bool _isOneSize(String label) => RegExp(
      r'^(one\s*size.*|osfa|osfm|o/s|os|adjustable|standard|free\s*size)$',
    ).hasMatch(label);

final _mixed = RegExp(r'^(\d+)(?:[\s-]+(\d+)\s*/\s*(\d+))?');
final _decimal = RegExp(r'^(\d+\.\d+)');

int? _parseEighths(String label) {
  final dec = _decimal.firstMatch(label);
  if (dec != null) {
    final v = double.tryParse(dec.group(1)!);
    return v == null ? null : (v * 8).round();
  }
  final m = _mixed.firstMatch(label);
  if (m == null) return null;
  final whole = int.parse(m.group(1)!);
  var eighths = whole * 8;
  if (m.group(2) != null) {
    final num = int.parse(m.group(2)!);
    final den = int.parse(m.group(3)!);
    if (den == 0) return null;
    eighths += (num * 8 / den).round();
  }
  return eighths;
}

const _letterWords = <String, String>{
  'xs': 'XS',
  'x-small': 'XS',
  'xsmall': 'XS',
  'extra small': 'XS',
  's': 'S',
  'sm': 'S',
  'small': 'S',
  'm': 'M',
  'md': 'M',
  'med': 'M',
  'medium': 'M',
  'l': 'L',
  'lg': 'L',
  'large': 'L',
  'xl': 'XL',
  'x-large': 'XL',
  'xlarge': 'XL',
  'extra large': 'XL',
  'xxl': 'XXL',
  '2xl': 'XXL',
  'xx-large': 'XXL',
  'xxlarge': 'XXL',
};

Set<String>? _letterFamily(String label) {
  final normalized = label
      .replaceAll(RegExp(r'xx[\s-]?large'), 'xxl')
      .replaceAll(RegExp(r'x[\s-]?large|extra[\s-]?large'), 'xl')
      .replaceAll(RegExp(r'x[\s-]?small|extra[\s-]?small'), 'xs');
  final parts = normalized
      .split(RegExp(r'[/-]'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return null;
  final letters = <String>{};
  for (final part in parts) {
    final letter = _letterWords[part];
    if (letter == null) return null;
    letters.add(letter);
  }
  return letters;
}
