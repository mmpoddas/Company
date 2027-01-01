import 'package:flutter_test/flutter_test.dart';
import 'package:mishraa/models.dart';

void main() {
  test('Mishraa constants match package and semver', () {
    expect(AppConstants.packageName, 'com.mishraa.app');
    expect(AppConstants.versionName, '2.0.1');
    expect(AppConstants.versionCode, 20001);
  });
}
