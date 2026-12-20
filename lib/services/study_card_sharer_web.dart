import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'study_card_sharer_types.dart';
import 'timetable_exporter.dart';

/// 모바일 웹에서는 Web Share API(`navigator.share`)로 인스타·카카오톡 공유 시트를 우선 호출하고,
/// 미지원 브라우저(데스크톱 등)에서는 즉시 PNG 파일 다운로드로 폴백한다.
Future<ShareCardOutcome> shareOrSaveStudyCardPng(
  Uint8List bytes, {
  required String fileName,
  required String caption,
}) async {
  try {
    final file = web.File(
      <web.BlobPart>[bytes.toJS].toJS,
      fileName,
      web.FilePropertyBag(type: 'image/png'),
    );
    final shareData = web.ShareData(
      files: <web.File>[file].toJS,
      title: '모두의 시험 · 공부 인증',
      text: caption,
    );
    if (web.window.navigator.canShare(shareData)) {
      await web.window.navigator.share(shareData).toDart;
      return ShareCardOutcome.sharedNative;
    }
  } catch (err) {
    final msg = err.toString();
    if (msg.contains('AbortError')) {
      return ShareCardOutcome.cancelled;
    }
  }

  final downloaded = await downloadTimetablePng(bytes, fileName);
  return downloaded
      ? ShareCardOutcome.downloadedFile
      : ShareCardOutcome.fallbackPreview;
}

/// 웹 환경에서는 목적지별로 Web Share API 또는 PNG 직접 다운로드를 사용한다.
Future<ShareCardOutcome> shareStudyCardPngWithDestination(
  Uint8List bytes, {
  required String fileName,
  required String caption,
  required ShareCardDestination destination,
}) async {
  switch (destination) {
    case ShareCardDestination.saveImage:
      final downloaded = await downloadTimetablePng(bytes, fileName);
      return downloaded
          ? ShareCardOutcome.downloadedFile
          : ShareCardOutcome.fallbackPreview;
    case ShareCardDestination.instagramStory:
    case ShareCardDestination.systemShare:
      return shareOrSaveStudyCardPng(
        bytes,
        fileName: fileName,
        caption: caption,
      );
  }
}
