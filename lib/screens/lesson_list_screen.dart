// 화면 1: 수업 목록 (날짜별, 최근 날짜부터)

import 'package:flutter/material.dart';

import '../models/lesson.dart';
import '../services/storage.dart';
import 'lesson_edit_screen.dart';
import 'pdf_screen.dart';

class LessonListScreen extends StatefulWidget {
  const LessonListScreen({super.key});

  @override
  State<LessonListScreen> createState() => _LessonListScreenState();
}

class _LessonListScreenState extends State<LessonListScreen> {
  List<Lesson> _lessons = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => setState(() => _lessons = Storage.loadLessons());

  /// 다른 화면을 열고, 돌아오면 목록을 다시 읽음
  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    // 날짜별로 묶기
    final byDate = <String, List<Lesson>>{};
    for (final l in _lessons) {
      byDate.putIfAbsent(dateKey(l.date), () => []).add(l);
    }
    final dates = byDate.keys.toList()..sort((a, b) => b.compareTo(a)); // 최근 날짜 먼저

    return Scaffold(
      appBar: AppBar(
        title: const Text('수업 목록'),
        actions: [
          TextButton.icon(
            onPressed: () => _open(const PdfScreen()),
            icon: const Icon(Icons.picture_as_pdf),
            label: const Text('PDF 만들기'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(const LessonEditScreen()),
        icon: const Icon(Icons.add),
        label: const Text('수업 추가'),
      ),
      body: _lessons.isEmpty
          ? const Center(child: Text('아직 수업이 없어요.\n아래 [수업 추가]를 눌러 주세요.', textAlign: TextAlign.center))
          : ListView(
              // FAB 높이 + 시스템 내비게이션 바 높이만큼 아래 여백
              padding: EdgeInsets.only(bottom: 88 + MediaQuery.paddingOf(context).bottom),
              children: [
                for (final d in dates) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text(formatMdWeek(DateTime.parse(d)),
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  for (final l in byDate[d]!..sort(compareLessons)) _tile(l),
                ],
              ],
            ),
    );
  }

  Widget _tile(Lesson l) {
    final parts = ['${l.period}교시', l.room, if (l.course.isNotEmpty) l.course];
    final photoText = '사진 ${l.photos.length}/$maxPhotos';
    // 한 줄: 교시 · 강의실 · 교육과정명 · 사진 n/3 (3장이 안 되면 사진 부분을 주황색)
    return ListTile(
      title: Text.rich(TextSpan(children: [
        TextSpan(text: '${parts.join(' · ')} · '),
        TextSpan(
          text: photoText,
          style: l.photosIncomplete
              ? TextStyle(color: Colors.orange.shade800, fontWeight: FontWeight.bold)
              : null,
        ),
      ])),
      trailing: IconButton(
        tooltip: '이 수업만 PDF',
        icon: const Icon(Icons.picture_as_pdf_outlined),
        onPressed: () => _open(PdfScreen(single: l)),
      ),
      onTap: () => _open(LessonEditScreen(lesson: l)),
    );
  }
}
