// 사진 가져오기: 카메라/갤러리 → 촬영 시각 읽기 → JPEG 변환·축소 → 앱 폴더에 저장

import 'package:exif/exif.dart';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';

import '../models/lesson.dart';
import 'storage.dart';

class PhotoService {
  static final _picker = ImagePicker();

  /// 카메라로 1장 찍기
  static Future<List<XFile>> takePhoto() async {
    final x = await _picker.pickImage(source: ImageSource.camera);
    return x == null ? [] : [x];
  }

  /// 갤러리에서 고르기 (남은 칸 수만큼)
  static Future<List<XFile>> pickFromGallery(int remaining) async {
    if (remaining <= 0) return [];
    if (remaining == 1) {
      // pickMultiImage의 limit는 2 이상만 되므로 1장 남았을 땐 한 장 고르기
      final x = await _picker.pickImage(source: ImageSource.gallery);
      return x == null ? [] : [x];
    }
    final list = await _picker.pickMultiImage(limit: remaining);
    return list.take(remaining).toList(); // 기기에 따라 limit가 안 먹을 수 있어서 한 번 더 자름
  }

  /// 고른 사진 1장을 저장하고 LessonPhoto로 돌려줌
  static Future<LessonPhoto> importPhoto(XFile x, int seq) async {
    final original = await x.readAsBytes();

    // 촬영 시각: EXIF → 파일 수정 시각 → 지금(추가한 시각)
    DateTime takenAt = await _readExifTime(original) ??
        await _fileModified(x) ??
        DateTime.now();

    // 1단계 (폰 기본 기능 사용): HEIC도 읽어서 JPEG로 바꾸고, EXIF 회전대로 바로 세움
    final upright = await FlutterImageCompress.compressWithList(
      original,
      minWidth: 1600,
      minHeight: 1600,
      quality: 95,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
      keepExif: false,
    );

    // 2단계: 긴 변 1600px, 품질 85로 맞춤
    // (1단계 축소는 '짧은 변' 기준이라 긴 변을 정확히 맞추려고 한 번 더 함)
    final jpeg = await _resizeLongSide(upright);

    final name = '${DateTime.now().microsecondsSinceEpoch}_$seq.jpg';
    await Storage.photoFile(name).writeAsBytes(jpeg);
    return LessonPhoto(fileName: name, takenAt: takenAt, seq: seq);
  }

  static Future<DateTime?> _readExifTime(Uint8List bytes) async {
    try {
      final tags = await readExifFromBytes(bytes);
      final raw = (tags['EXIF DateTimeOriginal'] ?? tags['Image DateTime'])?.printable;
      if (raw == null) return null;
      // 형식: "2026:11:03 10:15:22"
      final m = RegExp(r'(\d{4}):(\d{2}):(\d{2}) (\d{2}):(\d{2}):(\d{2})').firstMatch(raw);
      if (m == null) return null;
      final v = List.generate(6, (i) => int.parse(m.group(i + 1)!));
      return DateTime(v[0], v[1], v[2], v[3], v[4], v[5]);
    } catch (_) {
      return null;
    }
  }

  static Future<DateTime?> _fileModified(XFile x) async {
    try {
      return await x.lastModified();
    } catch (_) {
      return null;
    }
  }
}

/// 긴 변을 1600px로 줄이고 품질 85로 저장 (flutter_image_compress만 사용)
///
/// flutter_image_compress는 '줄임 비율 = min(가로/minWidth, 세로/minHeight)'로 계산한다.
/// 그래서 짧은 변 쪽 최소값을 1로 주면 긴 변 기준으로 줄어든다.
Future<Uint8List> _resizeLongSide(Uint8List bytes) async {
  const maxSide = 1600;
  final (w, h) = await _imageSize(bytes);
  final landscape = w >= h;
  return FlutterImageCompress.compressWithList(
    bytes,
    minWidth: landscape ? maxSide : 1,
    minHeight: landscape ? 1 : maxSide,
    quality: 85,
    format: CompressFormat.jpeg,
    autoCorrectionAngle: false, // 1단계에서 이미 바로 세움
    keepExif: false,
  );
}

/// 사진 가로·세로 크기만 읽기 (전체를 풀지 않음)
Future<(int, int)> _imageSize(Uint8List bytes) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final desc = await ui.ImageDescriptor.encoded(buffer);
  final size = (desc.width, desc.height);
  desc.dispose();
  buffer.dispose();
  return size;
}
