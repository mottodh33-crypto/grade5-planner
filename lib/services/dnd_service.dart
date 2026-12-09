import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 기기 방해금지(DND) 자동 전환 지원 및 권한 상태.
enum DndAvailability {
  unsupported,
  needsPermission,
  granted,
}

/// 타이머 실행 중 기기 방해금지(Do Not Disturb) 모드를 제어하는 서비스.
abstract class DndService {
  Future<DndAvailability> getAvailability();

  Future<bool> enableDnd();

  Future<bool> restoreDnd();

  Future<bool> openPolicyAccessSettings();
}

/// Android `NotificationManager` MethodChannel 기반 기본 구현.
///
/// 웹/비-Android 환경에서는 에러 없이 [DndAvailability.unsupported]로 안전하게 폴백한다.
class PlatformDndService implements DndService {
  const PlatformDndService();

  static const MethodChannel _channel =
      MethodChannel('com.modunaesin.app/dnd');

  bool get _isAndroidPlatform =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<DndAvailability> getAvailability() async {
    if (!_isAndroidPlatform) {
      return DndAvailability.unsupported;
    }
    try {
      final supported = await _channel.invokeMethod<bool>('isSupported');
      if (supported != true) {
        return DndAvailability.unsupported;
      }
      final granted = await _channel.invokeMethod<bool>('hasPolicyAccess');
      return granted == true
          ? DndAvailability.granted
          : DndAvailability.needsPermission;
    } on MissingPluginException {
      return DndAvailability.unsupported;
    } on PlatformException {
      return DndAvailability.unsupported;
    }
  }

  @override
  Future<bool> enableDnd() async {
    if (!_isAndroidPlatform) return false;
    try {
      final enabled = await _channel.invokeMethod<bool>('enableDnd');
      return enabled == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> restoreDnd() async {
    if (!_isAndroidPlatform) return false;
    try {
      final restored = await _channel.invokeMethod<bool>('restoreDnd');
      return restored == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> openPolicyAccessSettings() async {
    if (!_isAndroidPlatform) return false;
    try {
      final opened =
          await _channel.invokeMethod<bool>('openPolicyAccessSettings');
      return opened == true;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
