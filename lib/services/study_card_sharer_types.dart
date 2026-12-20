import 'dart:typed_data';

/// 1탭 공부 인증샷 이미지 공유 결과.
enum ShareCardOutcome {
  sharedNative,
  sharedInstagramStory,
  downloadedFile,
  cancelled,
  fallbackPreview,
}

/// 공유 버튼별 목적지 유형.
enum ShareCardDestination {
  systemShare,
  instagramStory,
  saveImage,
}

/// 생성된 인증샷 PNG 바이트를 1탭으로 OS 공유 시트/웹 공유 또는 다운로드로 전달하는 함수 시그니처.
typedef StudyCardPngSharer = Future<ShareCardOutcome> Function(
  Uint8List bytes, {
  required String fileName,
  required String caption,
});
