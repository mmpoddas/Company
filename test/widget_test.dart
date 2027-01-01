import 'package:flutter_test/flutter_test.dart';
import 'package:mishraa/models.dart';
import 'package:mishraa/services/youtube_service.dart';

void main() {
  test('Mishraa constants match package and semver', () {
    expect(AppConstants.packageName, 'com.mishraa.app');
    expect(AppConstants.versionName, '2.4.0');
    expect(AppConstants.versionCode, 20400);
    expect(AppConstants.googleWebClientId, endsWith('.apps.googleusercontent.com'));
  });

  test('isValidStreamUri rejects empty or hostless URIs', () {
    expect(MishraaYouTubeService.isValidStreamUri(''), isFalse);
    expect(MishraaYouTubeService.isValidStreamUri('   '), isFalse);
    expect(MishraaYouTubeService.isValidStreamUri('/relative/path'), isFalse);
    expect(MishraaYouTubeService.isValidStreamUri('https:///missing-host'), isFalse);
    expect(MishraaYouTubeService.isValidStreamUri('ftp://example.com/audio.m4a'), isFalse);
    expect(
      MishraaYouTubeService.isValidStreamUri('https://rr1---sn.googlevideo.com/videoplayback?itag=140'),
      isTrue,
    );
  });
}
