import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'study_card_sharer_types.dart';

const MethodChannel _shareChannel = MethodChannel('com.modunaesin.app/dnd');

/// Android에서는 OS 기본 공유 시트(인스타·카카오톡·갤러리 저장 등)를 1탭으로 호출하고,
/// 그 외 비웹 환경에서는 고해상도 미리보기 모달로 안전하게 폴백한다.
Future<ShareCardOutcome> shareOrSaveStudyCardPng(
  Uint8List bytes, {
  required String fileName,
  required String caption,
}) async {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    try {
      final shared = await _shareChannel.invokeMethod<bool>(
        'sharePngImage',
        <String, Object>{
          'bytes': bytes,
          'fileName': fileName,
          'caption': caption,
        },
      );
      if (shared == true) {
        return ShareCardOutcome.sharedNative;
      }
    } on MissingPluginException {
      return ShareCardOutcome.fallbackPreview;
    } on PlatformException {
      return ShareCardOutcome.fallbackPreview;
    }
  }
  return ShareCardOutcome.fallbackPreview;
}
