import 'package:flutter_test/flutter_test.dart';
import 'package:mishraa/models.dart';
import 'package:mishraa/services/google_youtube_service.dart';
import 'package:mishraa/services/youtube_service.dart';

void main() {
  test('Mishraa constants match package and semver', () {
    expect(AppConstants.packageName, 'com.mishraa.app');
    expect(AppConstants.versionName, '3.1.0');
    expect(AppConstants.versionCode, 30100);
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

  test('isSuspendedResponse blocks ONLY suspended YouTube accounts', () {
    expect(
      GoogleYouTubeService.isSuspendedResponse(
        403,
        '{"error":{"message":"Account suspended.","errors":[{"reason":"accountSuspended"}]}}',
      ),
      isTrue,
    );
    expect(
      GoogleYouTubeService.isSuspendedResponse(
        403,
        '{"error":{"message":"Your YouTube channel has been terminated.","errors":[{"reason":"channelSuspended"}]}}',
      ),
      isTrue,
    );
    expect(
      GoogleYouTubeService.isSuspendedResponse(
        403,
        '{"error":{"message":"No channel yet.","errors":[{"reason":"youtubeSignupRequired"}]}}',
      ),
      isFalse,
    );
    expect(
      GoogleYouTubeService.isSuspendedResponse(
        403,
        '{"error":{"message":"Quota exceeded.","errors":[{"reason":"quotaExceeded"}]}}',
      ),
      isFalse,
    );
    expect(
      GoogleYouTubeService.isSuspendedResponse(
        200,
        '{"items":[]}',
      ),
      isFalse,
    );
  });
}
