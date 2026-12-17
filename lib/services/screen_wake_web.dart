import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

JSObject? _activeSentinel;

/// 웹 브라우저의 Screen Wake Lock API(`navigator.wakeLock`)를 안전하게 제어한다.
Future<void> setWebScreenWakeLock(bool enabled) async {
  try {
    final nav = web.window.navigator as JSObject;
    if (!nav.has('wakeLock')) return;
    final wakeLock = nav.getProperty<JSObject?>('wakeLock'.toJS);
    if (wakeLock == null) return;

    if (enabled) {
      if (_activeSentinel != null) return;
      final promise = wakeLock.callMethod<JSPromise<JSObject>>(
        'request'.toJS,
        'screen'.toJS,
      );
      _activeSentinel = await promise.toDart;
    } else {
      final sentinel = _activeSentinel;
      _activeSentinel = null;
      if (sentinel != null && sentinel.has('release')) {
        await sentinel.callMethod<JSPromise<JSAny?>>('release'.toJS).toDart;
      }
    }
  } catch (_) {
    // 브라우저 정책(미지원, 저전력 모드, 비활성 탭)으로 거부되면 조용히 폴백한다.
  }
}
