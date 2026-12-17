import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 공부/시험 타이머 중 기기 화면 고정(Android Screen Pinning)을 제어하는 서비스.
///
/// Android OS 기본 기능(`Activity.startLockTask()`)을 호출하여 별도의 특수 권한 없이도
/// 공부 중 홈/최근앱 이탈 및 타 앱 전환을 차단할 수 있도록 돕는다.
abstract class FocusLockService {
  Future<bool> isPinningSupported();

  Future<bool> isPinned();

  Future<bool> startPinning();

  Future<bool> stopPinning();
}

/// Android `startLockTask` MethodChannel 기반 기본 구현.
///
/// 웹·iOS·비지원 환경에서는 예외 없이 `false`를 반환한다.
class PlatformFocusLockService implements FocusLockService {
  const PlatformFocusLockService();

  static const MethodChannel _channel =
      MethodChannel('com.modunaesin.app/dnd');

  bool get _isAndroidPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<bool> isPinningSupported() async {
    if (!_isAndroidPlatform) return false;
    try {
      final supported =
          await _channel.invokeMethod<bool>('isAppPinningSupported');
      return supported == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> isPinned() async {
    if (!_isAndroidPlatform) return false;
    try {
      final pinned = await _channel.invokeMethod<bool>('isAppPinned');
      return pinned == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> startPinning() async {
    if (!_isAndroidPlatform) return false;
    try {
      final started = await _channel.invokeMethod<bool>('startAppPinning');
      return started == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> stopPinning() async {
    if (!_isAndroidPlatform) return false;
    try {
      final stopped = await _channel.invokeMethod<bool>('stopAppPinning');
      return stopped == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
