import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'study_card_sharer_types.dart';

const MethodChannel _shareChannel = MethodChannel('com.modunaesin.app/dnd');

bool get _isMobileShareSupported =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

/// Android / iOS에서는 OS 기본 공유 시트(인스타·카카오톡·갤러리 저장 등)를 1탭으로 호출하고,
/// 그 외 비웹 환경에서는 고해상도 미리보기 모달로 안전하게 폴백한다.
Future<ShareCardOutcome> shareOrSaveStudyCardPng(
  Uint8List bytes, {
  required String fileName,
  required String caption,
}) async {
  if (_isMobileShareSupported) {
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

/// 목적지(시스템 공유 · 인스타그램 스토리 직행 · 이미지 저장)에 맞춰 인증샷 PNG를 전달한다.
Future<ShareCardOutcome> shareStudyCardPngWithDestination(
  Uint8List bytes, {
  required String fileName,
  required String caption,
  required ShareCardDestination destination,
}) async {
  if (!_isMobileShareSupported) {
    return ShareCardOutcome.fallbackPreview;
  }

  switch (destination) {
    case ShareCardDestination.systemShare:
      return shareOrSaveStudyCardPng(
        bytes,
        fileName: fileName,
        caption: caption,
      );
    case ShareCardDestination.instagramStory:
      try {
        final mode = await _shareChannel.invokeMethod<String>(
          'sharePngToInstagramStory',
          <String, Object>{
            'bytes': bytes,
            'fileName': fileName,
            'caption': caption,
          },
        );
        if (mode == 'instagram_story') {
          return ShareCardOutcome.sharedInstagramStory;
        }
        if (mode == 'system_share') {
          return ShareCardOutcome.sharedNative;
        }
        return ShareCardOutcome.fallbackPreview;
      } on MissingPluginException {
        return ShareCardOutcome.fallbackPreview;
      } on PlatformException {
        return ShareCardOutcome.fallbackPreview;
      }
    case ShareCardDestination.saveImage:
      try {
        final saved = await _shareChannel.invokeMethod<bool>(
          'savePngToGallery',
          <String, Object>{
            'bytes': bytes,
            'fileName': fileName,
          },
        );
        if (saved == true) {
          return ShareCardOutcome.downloadedFile;
        }
      } on MissingPluginException {
        return ShareCardOutcome.fallbackPreview;
      } on PlatformException {
        // 갤러리 직접 저장이 불가능한 환경(예: iOS 미설정/구버전 Android)은 시스템 공유로 전환
      }
      return shareOrSaveStudyCardPng(
        bytes,
        fileName: fileName,
        caption: caption,
      );
  }
}
