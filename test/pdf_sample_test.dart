// PDF 양식 확인용 테스트
// 샘플 수업 3건(사진 3장 / 1장 / 0장)으로 PDF를 만들어 build/check/ 에 저장한다.
// 실행: flutter test test/pdf_sample_test.dart

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:photo_proof/models/lesson.dart';
import 'package:photo_proof/pdf/proof_pdf.dart';

/// 가짜 사진 (가로/세로 비율 확인용 색 상자, 검은 테두리) — 직접 PNG로 만듦
Uint8List fakePhoto(int w, int h, int r, int g, int b) {
  const t = 8; // 테두리 두께
  final raw = BytesBuilder();
  for (var y = 0; y < h; y++) {
    raw.addByte(0); // 줄마다 필터 없음
    for (var x = 0; x < w; x++) {
      final edge = x < t || y < t || x >= w - t || y >= h - t;
      raw.add(edge ? const [0, 0, 0] : [r, g, b]);
    }
  }
  final out = BytesBuilder()..add(const [137, 80, 78, 71, 13, 10, 26, 10]);
  void chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    out
      ..add(_u32(data.length))
      ..add(body)
      ..add(_u32(_crc32(body)));
  }
  chunk('IHDR', [..._u32(w), ..._u32(h), 8, 2, 0, 0, 0]); // 8비트 RGB
  chunk('IDAT', zlib.encode(raw.toBytes()));
  chunk('IEND', const []);
  return out.toBytes();
}

List<int> _u32(int v) => [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255];

int _crc32(List<int> bytes) {
  var c = 0xffffffff;
  for (final b in bytes) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xedb88320 ^ (c >> 1) : c >> 1;
    }
  }
  return c ^ 0xffffffff;
}

pw.Font font(String name) =>
    pw.Font.ttf(File('assets/fonts/$name.ttf').readAsBytesSync().buffer.asByteData());

void main() {
  test('샘플 PDF 만들기', () async {
    final fonts = ProofFonts(
      myeongjo: font('NanumMyeongjo-Regular'),
      myeongjoBold: font('NanumMyeongjo-Bold'),
    );
    final day = DateTime(2026, 10, 29);
    Lesson lesson(int period, String room, String course, {int? start}) => Lesson(
        id: '$period', instructor: '홍길동', room: room, course: course,
        date: day, period: period, startMin: start);

    // 일부러 순서를 섞어서 넣음 → PDF는 교시순이어야 함
    final pages = [
      ProofPage(lesson(4, '204호', ''), []), // 사진 0장
      ProofPage(lesson(1, '202호', 'AI 기초'), [
        fakePhoto(1600, 1200, 230, 120, 120), // 가로 사진
        fakePhoto(1200, 1600, 120, 200, 120), // 세로 사진
        fakePhoto(1600, 900, 120, 140, 230), // 넓은 가로 사진
      ]),
      ProofPage(
          lesson(2, '203호', '스마트폰으로 시작하는 생성형 AI 활용 실습과 디지털 금융 안전 교육 심화 과정',
              start: 13 * 60 + 10),
          [fakePhoto(1200, 1600, 200, 200, 120)]), // 사진 1장 + 아주 긴 과정명
    ];
    pages.sort((a, b) => compareLessons(a.lesson, b.lesson));

    final bytes = await buildProofPdf(pages, fonts);
    Directory('build/check').createSync(recursive: true);
    File('build/check/${proofFileName(day)}').writeAsBytesSync(bytes);
    expect(proofFileName(day), '디지털배움터 교육 사진 증빙 양식(1029).pdf');
  });

  test('교시 자동 선택', () {
    int at(int h, int m) => autoPeriod(DateTime(2026, 1, 1, h, m));
    expect(at(8, 0), 1);
    expect(at(11, 59), 1);
    expect(at(12, 30), 2); // 쉬는 시간 → 다음 교시
    expect(at(15, 30), 3);
    expect(at(18, 30), 4); // 쉬는 시간 → 다음 교시
    expect(at(23, 0), 4);
  });
}
