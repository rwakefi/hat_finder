import 'package:flutter_test/flutter_test.dart';
import 'package:hat_finder/models/head_measurement_profile.dart';
import 'package:hat_finder/models/head_shape_profile.dart';
import 'package:hat_finder/services/fit_profile_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FitProfileStore.current.value = null;
  });

  test('saves and restores head shape and measurement', () async {
    await FitProfileStore.save(
      shape: HeadShapeProfile.roundOval,
      measurement: const HeadMeasurementProfile(circumferenceCm: 58),
    );

    FitProfileStore.current.value = null;
    final loaded = await FitProfileStore.load();

    expect(loaded!.shape, same(HeadShapeProfile.roundOval));
    expect(loaded.measurement!.circumferenceCm, 58);
    expect(loaded.measurement!.sizeEstimate!.usSize, '7 1/4');
    expect(FitProfileStore.current.value, same(loaded));
  });

  test('clear removes the saved profile', () async {
    await FitProfileStore.save(shape: HeadShapeProfile.longOval);
    await FitProfileStore.clear();

    expect(FitProfileStore.current.value, isNull);
    expect(await FitProfileStore.load(), isNull);
  });

  test('unreadable saved data is ignored', () async {
    SharedPreferences.setMockInitialValues({'fit_profile_v1': 'not json'});
    expect(await FitProfileStore.load(), isNull);
  });
}
