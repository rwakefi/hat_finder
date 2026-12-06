import 'package:flutter_test/flutter_test.dart';
import 'package:hat_finder/models/hat_size.dart';
import 'package:hat_finder/models/head_measurement_profile.dart';
import 'package:hat_finder/models/head_shape_profile.dart';
import 'package:hat_finder/services/shopify_service.dart';

void main() {
  group('circumference to US hat size', () {
    final chart = <double, String>{
      54.0: '6 3/4',
      55.0: '6 7/8',
      56.0: '7',
      57.0: '7 1/8',
      58.0: '7 1/4',
      59.0: '7 3/8',
      60.0: '7 1/2',
      61.0: '7 5/8',
      62.0: '7 3/4',
    };
    chart.forEach((cm, size) {
      test('$cm cm is $size', () {
        expect(hatSizeForCircumferenceCm(cm)!.usSize, size);
      });
    });

    test('letters follow the usual maker chart', () {
      expect(hatSizeForCircumferenceCm(55)!.letter, 'S');
      expect(hatSizeForCircumferenceCm(57)!.letter, 'M');
      expect(hatSizeForCircumferenceCm(58)!.letter, 'L');
      expect(hatSizeForCircumferenceCm(61)!.letter, 'XL');
      expect(hatSizeForCircumferenceCm(63)!.letter, 'XXL');
    });

    test('ignores measurements that cannot be a head', () {
      expect(hatSizeForCircumferenceCm(22.5), isNull);
      expect(hatSizeForCircumferenceCm(120), isNull);
      expect(hatSizeForCircumferenceCm(null), isNull);
    });
  });

  group('known size text', () {
    test('reads fractions, decimals and letters', () {
      expect(hatSizeFromKnownSize('7 1/4')!.usSize, '7 1/4');
      expect(hatSizeFromKnownSize('7-3/8')!.usSize, '7 3/8');
      expect(hatSizeFromKnownSize('7.25')!.usSize, '7 1/4');
      expect(hatSizeFromKnownSize(' Large ')!.letter, 'L');
      expect(hatSizeFromKnownSize('xl')!.letter, 'XL');
    });

    test('rejects text that is not a hat size', () {
      expect(hatSizeFromKnownSize('big'), isNull);
      expect(hatSizeFromKnownSize('58'), isNull);
      expect(hatSizeFromKnownSize(''), isNull);
    });
  });

  group('matching catalog size labels', () {
    final size = hatSizeForCircumferenceCm(58)!; // 7 1/4, L

    test('matches the numeric size only when equal', () {
      expect(size.matchesSizeLabel('7 1/4'), isTrue);
      expect(size.matchesSizeLabel('7 1/8'), isFalse);
      expect(size.matchesSizeLabel('7'), isFalse);
    });

    test('matches the equivalent letter size and dual labels', () {
      expect(size.matchesSizeLabel('Large'), isTrue);
      expect(size.matchesSizeLabel('L/XL'), isTrue);
      expect(size.matchesSizeLabel('Medium'), isFalse);
      expect(size.matchesSizeLabel('2XL'), isFalse);
    });

    test('reads the labels the store really uses', () {
      expect(size.matchesSizeLabel('L-XL'), isTrue);
      expect(size.matchesSizeLabel('S-M'), isFalse);
      expect(size.matchesSizeLabel('Medium/Large [58cm]'), isTrue);
      expect(size.matchesSizeLabel('Small [56cm]'), isFalse);
      expect(size.matchesSizeLabel('X-Large [60cm]'), isFalse);
      expect(
        hatSizeForCircumferenceCm(61)!.matchesSizeLabel('X-Large [60cm]'),
        isTrue,
      );
      expect(
        hatSizeFromKnownSize('7 1/2')!.matchesSizeLabel('X-Large [60cm]'),
        isTrue,
      );
      expect(hatSizeFromKnownSize('XX-Large')!.letter, 'XXL');
      for (final label in ['S-M', 'Small [55cm]', 'XX-Large [62cm]', '8']) {
        expect(isRecognisedHatSizeLabel(label), isTrue, reason: label);
      }
      expect(isRecognisedHatSizeLabel('0-3 Month'), isFalse);
    });

    test('one-size hats fit everyone', () {
      expect(size.matchesSizeLabel('One size'), isTrue);
      expect(size.matchesSizeLabel('OSFA'), isTrue);
      expect(size.matchesSizeLabel('Adjustable'), isTrue);
    });
  });

  test('a known size wins over the tape measure', () {
    const profile = HeadMeasurementProfile(
      circumferenceCm: 58,
      knownHatSize: '7 3/8',
    );
    expect(profile.sizeEstimate!.usSize, '7 3/8');
    expect(
      const HeadMeasurementProfile(circumferenceCm: 58).shortLabel,
      contains('about size 7 1/4 (L)'),
    );
  });

  group('head shape recommendations', () {
    test('match real Shopify crown and brim labels', () {
      expect(
        HeadShapeProfile.longOval.favorsCrown('Gambler/Telescope/Buckaroo'),
        isTrue,
      );
      expect(HeadShapeProfile.longOval.favorsCrown("Cattleman's"), isFalse);
      expect(HeadShapeProfile.roundOval.favorsCrown("Cattleman's"), isTrue);
      expect(
        HeadShapeProfile.roundOval
            .favorsCrown('Brick/Rounded Brick/Minnick/CHL'),
        isTrue,
      );
      expect(
        HeadShapeProfile.regularOval
            .favorsBrim('J (George Strait, Medium Curved)'),
        isTrue,
      );
      expect(HeadShapeProfile.regularOval.favorsBrim(''), isFalse);
      expect(HeadShapeProfile.regularOval.favorsCrown(null), isFalse);
    });
  });

  test('size chips sort eighths in head-size order', () {
    final sizes = ['7 1/2', '7 3/8', 'Large', '6 7/8', '7 1/4', '7', '7 1/8']
      ..sort(ShopifyService.compareHatSizes);
    expect(sizes.last, '7 1/2');
    expect(
      sizes.where((s) => s != 'Large').toList(),
      ['6 7/8', '7', '7 1/8', '7 1/4', '7 3/8', '7 1/2'],
    );
  });
}
