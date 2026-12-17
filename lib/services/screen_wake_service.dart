import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'screen_wake_web_stub.dart'
    if (dart.library.js_interop) 'screen_wake_web.dart';

/// 타이머 실행 중 화면 꺼짐 방지(Wakelock)를 제어하는 추상 서비스.
abstract class ScreenWakeService {
  Future<void> setKeepScreenOn(bool enabled);
}

/// Android `FLAG_KEEP_SCREEN_ON` 및 웹 Screen Wake Lock을 지원하는 기본 구현.
class PlatformScreenWakeService implements ScreenWakeService {
  const PlatformScreenWakeService();

  static const MethodChannel _channel =
      MethodChannel('com.modunaesin.app/dnd');

  bool get _isAndroidPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    if (kIsWeb) {
      await setWebScreenWakeLock(enabled);
      return;
    }
    if (!_isAndroidPlatform) return;
    try {
      await _channel.invokeMethod<bool>(
        'setKeepScreenOn',
        <String, Object>{'enabled': enabled},
      );
    } on MissingPluginException {
      // 테스트·미등록 환경에서는 조용히 무시한다.
    } on PlatformException {
      // 플랫폼 오류로 타이머 동작을 막지 않는다.
    }
  }
}
