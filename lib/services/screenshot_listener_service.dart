import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 기기 스크린샷 촬영 이벤트를 감지하는 서비스.
///
/// Android 14+ (`registerScreenCaptureCallback`)와 iOS
/// (`UIApplication.userDidTakeScreenshotNotification`)는 별도 권한 없이 동작한다.
/// 웹 미리보기 및 미지원 OS에서는 빈 스트림으로 안전하게 폴백한다.
abstract class ScreenshotListenerService {
  Stream<void> get onScreenshot;

  void dispose();
}

/// MethodChannel 기반 네이티브 스크린샷 감지 기본 구현.
class PlatformScreenshotListenerService implements ScreenshotListenerService {
  PlatformScreenshotListenerService() {
    if (_isMobileSupported) {
      _channel.setMethodCallHandler(_handleMethodCall);
    }
  }

  static const MethodChannel _channel =
      MethodChannel('com.modunaesin.app/screenshot');

  final StreamController<void> _controller = StreamController<void>.broadcast();
  bool _disposed = false;

  bool get _isMobileSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onScreenshotDetected' && !_disposed) {
      _controller.add(null);
    }
    return null;
  }

  @override
  Stream<void> get onScreenshot => _controller.stream;

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    if (_isMobileSupported) {
      _channel.setMethodCallHandler(null);
    }
    _controller.close();
  }
}
