// 화면 3: PDF 만들기 → 미리보기 → 공유
// - 날짜를 고르면 그날 수업 전체를 한 PDF로
// - single이 있으면 그 수업 하나만

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/lesson.dart';
import '../pdf/proof_pdf.dart';
import '../services/storage.dart';

class PdfScreen extends StatefulWidget {
  final Lesson? single;
  const PdfScreen({super.key, this.single});

  @override
  State<PdfScreen> createState() => _PdfScreenState();
}

class _PdfScreenState extends State<PdfScreen> {
  late DateTime _date = widget.single?.date ?? _latestDate();

  /// 처음 열 때 날짜: 오늘 수업이 있으면 오늘, 없으면 가장 최근 수업 날짜
  static DateTime _latestDate() {
    final today = dateOnly(DateTime.now());
    final all = Storage.loadLessons();
    if (all.isEmpty || all.any((l) => l.date == today)) return today;
    return all.map((l) => l.date).reduce((a, b) => a.isAfter(b) ? a : b);
  }

  List<Lesson> get _lessons {
    if (widget.single != null) return [widget.single!];
    return Storage.loadLessons().where((l) => l.date == _date).toList()
      ..sort(compareLessons);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = dateOnly(d));
  }

  @override
  Widget build(BuildContext context) {
    final lessons = _lessons;
    final incomplete = lessons.where((l) => l.photosIncomplete).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.single == null ? 'PDF 만들기' : '이 수업 PDF'),
        actions: [
          if (widget.single == null)
            IconButton(
              tooltip: '날짜 고르기',
              icon: const Icon(Icons.event),
              onPressed: _pickDate,
            ),
        ],
      ),
      // 아래쪽 공유 버튼 줄이 시스템 내비게이션 바에 가려지지 않게
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // 위쪽 요약 (PDF에는 안 들어감)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  InkWell(
                    onTap: widget.single == null ? _pickDate : null,
                    child: Text(
                      '${formatMdWeek(_date)} 수업 ${lessons.length}건',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  if (incomplete > 0)
                    Text(
                      '사진이 3장 안 되는 수업 $incomplete건',
                      style: TextStyle(
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: lessons.isEmpty
                  ? const Center(child: Text('이 날짜에는 수업이 없어요.'))
                  : PdfPreview(
                      // 날짜가 바뀌면 미리보기를 새로 만듦
                      key: ValueKey('${dateKey(_date)}-${widget.single?.id}'),
                      build: (_) => _makePdf(lessons),
                      pdfFileName: proofFileName(_date),
                      allowSharing: true,
                      allowPrinting: false,
                      canChangePageFormat: false,
                      canChangeOrientation: false,
                      canDebug: false,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Future<Uint8List> _makePdf(List<Lesson> lessons) async {
    final fonts = ProofFonts(
      myeongjo: await _font('NanumMyeongjo-Regular'),
      myeongjoBold: await _font('NanumMyeongjo-Bold'),
    );
    final pages = <ProofPage>[];
    for (final l in lessons) {
      final photos = <Uint8List>[];
      for (final ph in l.sortedPhotos.take(maxPhotos)) {
        final file = Storage.photoFile(ph.fileName);
        if (await file.exists()) photos.add(await file.readAsBytes());
      }
      pages.add(ProofPage(l, photos));
    }
    return buildProofPdf(pages, fonts);
  }

  static Future<pw.Font> _font(String name) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/$name.ttf'));
}
