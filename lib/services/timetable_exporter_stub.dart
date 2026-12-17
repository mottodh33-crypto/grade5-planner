import 'dart:typed_data';

/// 비웹 환경(Android/iOS/테스트)에서는 브라우저 직접 다운로드 대신 미리보기 모달을 표시한다.
Future<bool> downloadTimetablePng(Uint8List bytes, String fileName) async {
  return false;
}

/// 비웹 환경에서는 클립보드 복사 안내로 폴백한다.
Future<bool> downloadJsonText(String jsonContent, String fileName) async {
  return false;
}
