// "디지털배움터 교육 사진 증빙" PDF 만들기
//
// 샘플 양식(docs/디지털배움터 교육 사진 증빙 양식.pdf)과 똑같이 맞추려고
// 모든 칸과 글자를 종이 위 좌표(mm)로 직접 놓는다. (숫자는 샘플을 재서 얻은 값)
// 이 파일은 Flutter 화면 코드에 기대지 않아서, 폰 없이 테스트로도 PDF를 만들어 볼 수 있다.

import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:vector_math/vector_math_64.dart' show Matrix4;

import '../models/lesson.dart';

/// PDF 한 쪽에 들어갈 내용: 수업 + 전·중·후 순서대로 정렬된 사진 바이트(최대 3장)
class ProofPage {
  final Lesson lesson;
  final List<Uint8List> photos;
  ProofPage(this.lesson, this.photos);
}

/// 글꼴: 모든 글자를 나눔명조로 씀 (앱은 assets에서, 테스트는 파일에서 읽어 넘김)
class ProofFonts {
  final pw.Font myeongjo; // 본문
  final pw.Font myeongjoBold; // 제목·표 라벨·전중후
  ProofFonts({required this.myeongjo, required this.myeongjoBold});

  /// 본문 글씨
  pw.TextStyle body(double size, {PdfColor? color}) =>
      pw.TextStyle(font: myeongjo, fontSize: size, color: color ?? PdfColors.black);

  /// 굵은 글씨
  pw.TextStyle bold(double size) =>
      pw.TextStyle(font: myeongjoBold, fontSize: size, color: PdfColors.black);

  /// 표 라벨 글씨
  pw.TextStyle label(double size) => bold(size);
}

/// 파일 이름: 디지털배움터 교육 사진 증빙 양식(1103).pdf
String proofFileName(DateTime date) =>
    '디지털배움터 교육 사진 증빙 양식(${date.month.toString().padLeft(2, '0')}${date.day.toString().padLeft(2, '0')}).pdf';

// ---- 색 ----
const _blue = PdfColor.fromInt(0xff0000ff); // 맨 아래 각주만 파란색 (나머지는 모두 검정)
const _gray = PdfColor.fromInt(0xfff2f2f2); // 라벨·머리줄 배경

// ---- 선 굵기 (pt) ----
const _thin = 0.36;
const _thick = 1.08;

const _mm = PdfPageFormat.mm;

// ---- 좌표 (mm) ----
const _left = 20.5;
const _right = 274.4;
const _infoTop = 49.1, _infoBottom = 53.6;
const _infoCols = [20.5, 40.2, 107.8, 141.2, 175.2, 203.1, 274.4];
const _headTop = 59.5, _photoTop = 65.5, _photoBottom = 154.6, _tableBottom = 165.1;
const _photoCols = [20.5, 105.1, 189.8, 274.4];

Future<Uint8List> buildProofPdf(List<ProofPage> pages, ProofFonts fonts) async {
  final doc = pw.Document(title: '디지털배움터 교육 사진 증빙');
  for (final page in pages) {
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4.landscape.copyWith(
          marginLeft: 0, marginRight: 0, marginTop: 0, marginBottom: 0),
      build: (context) => _buildPage(context, page, fonts),
    ));
  }
  return doc.save();
}

pw.Widget _buildPage(pw.Context context, ProofPage page, ProofFonts f) {
  final l = page.lesson;
  final my = f.body(12);

  return pw.Stack(children: [
    // 1. 왼쪽 위 양식 번호
    _at(20.0, 22.3, pw.Text('<양식 2. 교육 실적 사진 증빙 양식>', style: my)),

    // 2. 제목
    _box(_left, 30.6, _right - _left, null,
        pw.Center(
            child: pw.Text('디지털배움터 교육 사진 증빙',
                style: f.bold(18).copyWith(letterSpacing: 2.1)))),

    // 3. 강사 줄 (오른쪽 정렬, 보조강사는 항상 빈칸)
    _box(_left, 44.3, 273.9 - _left, null,
        pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
                '강사: ${l.instructor}  / 보조강사:     / 교육장소 : 안양 관양시장 상설교육장 ${l.room}',
                style: my.copyWith(letterSpacing: 0.33)))),

    // 4. 정보 표 (6칸)
    ..._infoRow(context, l, f),

    // 5. 사진 표
    ..._photoTable(page.photos, f),

    // 6. 각주 (파란 기울임 글씨)
    _at(19.7, 168.3, _italic(pw.Text(
        '※ 교육인원이 많아 사진 한 장에 모두 담기 어려운 경우는 출석 인원이 모두 안 찍혀도 무방하나 수기 출석부나 시스템 출석 기록 등 추가 증빙 필요',
        style: f.body(11, color: _blue).copyWith(letterSpacing: 0.63)))),
  ]);
}

List<pw.Widget> _infoRow(pw.Context context, Lesson l, ProofFonts f) {
  final label = f.label(10);
  final value = f.body(10);

  // 교육과정명이 칸보다 길면 한 줄에 들어갈 때까지 글자를 줄임 (최소 6pt)
  final courseWidth = (_infoCols[2] - _infoCols[1] - 2) * _mm;
  final courseSize = fitFontSize(f.myeongjo.getFont(context), l.course, courseWidth, 10, 6);

  final texts = <(String, pw.TextStyle, bool)>[
    ('교육과정명', label, true),
    (l.course, value.copyWith(fontSize: courseSize), false),
    ('교육실시ID', label, true),
    (l.eduId, value, false),
    ('교육일자', label, true),
    (_dateText(l), value, false),
  ];
  return [
    for (var i = 0; i < 6; i++)
      _cell(_infoCols[i], _infoTop, _infoCols[i + 1], _infoBottom,
          fill: texts[i].$3 ? _gray : null,
          child: pw.Text(texts[i].$1, style: texts[i].$2, maxLines: 1)),
  ];
}

/// "10월 29일 09시 30분 ~ 12시 00분" (샘플처럼 시는 두 자리)
String _dateText(Lesson l) {
  String hm(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}시 ${(m % 60).toString().padLeft(2, '0')}분';
  return '${l.date.month}월 ${l.date.day}일 ${hm(l.effectiveStart)} ~ ${hm(l.effectiveEnd)}';
}

List<pw.Widget> _photoTable(List<Uint8List> photos, ProofFonts f) {
  const heads = [
    ('전', '(교육 시작 후 20분 이내)'),
    ('중', '(교육 중간)'),
    ('후', '(교육 종료 전 20분 이내)'),
  ];
  return [
    for (var i = 0; i < 3; i++) ...[
      // 머리줄 (회색)
      _cell(_photoCols[i], _headTop, _photoCols[i + 1], _photoTop,
          fill: _gray,
          child: pw.RichText(
              text: pw.TextSpan(children: [
            pw.TextSpan(
                text: heads[i].$1, style: f.bold(14)),
            pw.TextSpan(
                text: heads[i].$2, style: f.body(11)),
          ]))),
      // 사진 칸: 비율 유지하며 칸 안에 맞춤, 가운데 정렬. 사진이 없으면 빈 칸
      _cell(_photoCols[i], _photoTop, _photoCols[i + 1], _photoBottom,
          child: i < photos.length
              ? pw.Padding(
                  padding: const pw.EdgeInsets.all(1 * _mm),
                  child: pw.Image(pw.MemoryImage(photos[i]), fit: pw.BoxFit.contain))
              : null),
    ],
    // 맨 아래 빈 줄 (3칸 합침, 항상 비움)
    _cell(_left, _photoBottom, _right, _tableBottom),
    // 사진 줄~맨 아래 줄 바깥 테두리는 굵은 선 (샘플과 같음)
    _box(_left, _photoTop, _right - _left, _tableBottom - _photoTop,
        pw.Container(
            decoration: const pw.BoxDecoration(
                border: pw.Border(
          left: pw.BorderSide(width: _thick),
          right: pw.BorderSide(width: _thick),
          bottom: pw.BorderSide(width: _thick),
        )))),
  ];
}

/// 한 줄에 들어가는 가장 큰 글자 크기 (0.5pt씩 줄임)
double fitFontSize(PdfFont font, String text, double maxWidth, double size, double min) {
  if (text.isEmpty) return size;
  while (size > min) {
    final w = font.stringMetrics(text).advanceWidth * size;
    if (w <= maxWidth) return size;
    size -= 0.5;
  }
  return min;
}

// ---- 좌표 배치 도우미 ----

/// 왼쪽 위 (x, y)mm 에 놓기
pw.Widget _at(double x, double y, pw.Widget child) =>
    pw.Positioned(left: x * _mm, top: y * _mm, child: child);

/// (x, y)mm 에 너비 w, 높이 h(mm) 상자로 놓기
pw.Widget _box(double x, double y, double w, double? h, pw.Widget child) => pw.Positioned(
    left: x * _mm,
    top: y * _mm,
    child: pw.SizedBox(width: w * _mm, height: h == null ? null : h * _mm, child: child));

/// 얇은 테두리 칸 (x1,y1)~(x2,y2)mm, 내용은 가운데
pw.Widget _cell(double x1, double y1, double x2, double y2, {PdfColor? fill, pw.Widget? child}) =>
    _box(x1, y1, x2 - x1, y2 - y1,
        pw.Container(
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
              color: fill, border: pw.Border.all(width: _thin)),
          child: child,
        ));

/// 기울임 글씨: 한글 글꼴엔 기울임체 파일이 없어서 글자를 비스듬히 눕혀 표현
pw.Widget _italic(pw.Widget child) => pw.Transform(
    transform: Matrix4.skewX(0.2), alignment: pw.Alignment.center, child: child);
