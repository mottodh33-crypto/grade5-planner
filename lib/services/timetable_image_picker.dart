import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart';

/// 시간표 과목/교시 블록에 넣을 이미지를 고르는 추상 인터페이스.
abstract class TimetableImagePicker {
  Future<String?> pickImageBase64();
}

/// 모바일(Android/iOS)과 웹(Chrome/Safari) 갤러리에서 사진을 선택해 Base64로 반환한다.
class GalleryTimetableImagePicker implements TimetableImagePicker {
  GalleryTimetableImagePicker({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  static const int _maxStoredBytes = 200 * 1024;

  @override
  Future<String?> pickImageBase64() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 420,
      maxHeight: 420,
      imageQuality: 72,
    );
    if (picked == null) return null;

    Uint8List bytes = await picked.readAsBytes();
    if (bytes.isEmpty) return null;

    if (bytes.lengthInBytes > _maxStoredBytes) {
      try {
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: 360,
        );
        final frame = await codec.getNextFrame();
        final data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        frame.image.dispose();
        codec.dispose();
        if (data != null && data.lengthInBytes > 0) {
          bytes = data.buffer.asUint8List();
        }
      } catch (_) {
        // 코덱 리사이즈 실패 시 원본 바이트를 그대로 유지한다.
      }
    }

    return base64Encode(bytes);
  }
}
