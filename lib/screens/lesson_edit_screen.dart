// 화면 2: 수업 입력/수정

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/lesson.dart';
import '../services/photo_service.dart';
import '../services/storage.dart';

class LessonEditScreen extends StatefulWidget {
  /// null이면 새 수업
  final Lesson? lesson;
  const LessonEditScreen({super.key, this.lesson});

  @override
  State<LessonEditScreen> createState() => _LessonEditScreenState();
}

class _LessonEditScreenState extends State<LessonEditScreen> {
  // 원본을 바로 고치지 않고 복사본을 고친다 → [저장]을 눌러야만 반영됨
  late final Lesson _l;
  late final bool _isNew = widget.lesson == null;

  late final _instructorCtrl = TextEditingController(text: _l.instructor);
  late final _courseCtrl = TextEditingController(text: _l.course);
  late final _eduIdCtrl = TextEditingController(text: _l.eduId);

  bool _busy = false; // 사진 처리 중

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _l = widget.lesson?.copy() ??
        Lesson(
          id: now.microsecondsSinceEpoch.toString(),
          instructor: Storage.instructor, // 지난번 입력한 강사 이름
          room: '',
          date: dateOnly(now),
          period: autoPeriod(now),
        );
  }

  @override
  void dispose() {
    _instructorCtrl.dispose();
    _courseCtrl.dispose();
    _eduIdCtrl.dispose();
    super.dispose();
  }

  // ---------------- 사진 ----------------

  int get _remaining => maxPhotos - _l.photos.length;

  Future<void> _addPhotos(Future<List<XFile>> Function() pick) async {
    final picked = await pick();
    if (picked.isEmpty) return;
    setState(() => _busy = true);
    try {
      for (final x in picked.take(_remaining)) {
        final seq = _l.photos.fold<int>(0, (m, p) => p.seq > m ? p.seq : m) + 1;
        final photo = await PhotoService.importPhoto(x, seq);
        setState(() => _l.photos.add(photo));
      }
    } catch (e) {
      _toast('사진을 가져오지 못했어요: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _removePhoto(LessonPhoto p) => setState(() => _l.photos.remove(p));

  // ---------------- 날짜·시간 ----------------

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _l.date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _l.date = dateOnly(d));
  }

  Future<void> _pickTime({required bool start}) async {
    final cur = start ? _l.effectiveStart : _l.effectiveEnd;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (t == null) return;
    setState(() {
      final m = t.hour * 60 + t.minute;
      start ? _l.startMin = m : _l.endMin = m;
    });
  }

  // ---------------- 저장·삭제 ----------------

  Future<void> _save() async {
    _l.instructor = _instructorCtrl.text.trim();
    _l.course = _courseCtrl.text.trim();
    _l.eduId = _eduIdCtrl.text.trim();
    if (_l.instructor.isEmpty) return _toast('강사 이름을 입력해 주세요.');
    if (_l.room.isEmpty) return _toast('강의실을 골라 주세요.');

    await Storage.saveLesson(_l);
    await Storage.setInstructor(_l.instructor);
    await Storage.addRecentCourse(_l.course);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('이 수업을 삭제할까요?'),
        content: const Text('사진도 함께 지워져요.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('삭제')),
        ],
      ),
    );
    if (ok != true) return;
    await Storage.deleteLesson(_l.id);
    if (mounted) Navigator.pop(context);
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  // ---------------- 화면 ----------------

  @override
  Widget build(BuildContext context) {
    final recent = Storage.recentCourses;
    final p = periodOf(_l.period);

    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? '수업 추가' : '수업 수정')),
      body: ListView(
        // 아래쪽에 시스템 내비게이션 바(홈 인디케이터) 높이만큼 여백 추가 → [저장] 버튼이 안 가려짐
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom),
        children: [
          TextField(
            controller: _instructorCtrl,
            decoration: const InputDecoration(labelText: '강사 이름 *'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _l.room.isEmpty ? null : _l.room,
            decoration: const InputDecoration(labelText: '강의실 *'),
            items: [for (final r in rooms) DropdownMenuItem(value: r, child: Text(r))],
            onChanged: (v) => setState(() => _l.room = v ?? ''),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _courseCtrl,
            decoration: InputDecoration(
              labelText: '교육과정명',
              hintText: '예: AI 기초',
              // 최근 입력값 고르기
              suffixIcon: recent.isEmpty
                  ? null
                  : PopupMenuButton<String>(
                      tooltip: '최근 입력값',
                      icon: const Icon(Icons.history),
                      onSelected: (v) => setState(() => _courseCtrl.text = v),
                      itemBuilder: (_) =>
                          [for (final c in recent) PopupMenuItem(value: c, child: Text(c))],
                    ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _eduIdCtrl,
            decoration: const InputDecoration(labelText: '교육실시ID'),
          ),
          const SizedBox(height: 12),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text('날짜  ${_l.date.year}. ${formatMdWeek(_l.date)}'),
            onTap: _pickDate,
          ),
          DropdownButtonFormField<int>(
            initialValue: _l.period,
            decoration: const InputDecoration(labelText: '교시 *'),
            items: [for (final pr in periods) DropdownMenuItem(value: pr.no, child: Text(pr.label))],
            onChanged: (v) => setState(() => _l.period = v ?? _l.period),
          ),
          Row(children: [
            Expanded(child: _timeTile('시작', _l.startMin, p.start, start: true)),
            Expanded(child: _timeTile('종료', _l.endMin, p.end, start: false)),
          ]),
          const Divider(height: 32),
          Text('사진 (${_l.photos.length}/$maxPhotos) · 찍은 시각 순서로 전·중·후가 정해져요',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          _photoSlots(),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy || _remaining == 0
                    ? null
                    : () => _addPhotos(PhotoService.takePhoto),
                icon: const Icon(Icons.photo_camera),
                label: const Text('카메라'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy || _remaining == 0
                    ? null
                    : () => _addPhotos(() => PhotoService.pickFromGallery(_remaining)),
                icon: const Icon(Icons.photo_library),
                label: const Text('갤러리'),
              ),
            ),
          ]),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _busy ? null : _save, child: const Text('저장')),
          if (!_isNew) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: _busy ? null : _delete,
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('삭제'),
            ),
          ],
        ],
      ),
    );
  }

  /// 시작·종료 시각: 비어 있으면 교시 시간을 흐리게 보여 줌
  Widget _timeTile(String label, int? value, int periodValue, {required bool start}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(
        value == null ? '${formatHm(periodValue)} (교시 시간)' : formatHm(value),
        style: value == null ? const TextStyle(color: Colors.grey) : null,
      ),
      onTap: () => _pickTime(start: start),
      trailing: value == null
          ? null
          : IconButton(
              tooltip: '비우기',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => start ? _l.startMin = null : _l.endMin = null),
            ),
    );
  }

  /// 사진 3칸 (전·중·후)
  Widget _photoSlots() {
    final photos = _l.sortedPhotos;
    const labels = ['전', '중', '후'];
    return Row(children: [
      for (var i = 0; i < maxPhotos; i++)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(children: [
              Text(labels[i], style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              AspectRatio(
                aspectRatio: 3 / 4,
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    color: Colors.grey.shade100,
                  ),
                  child: i < photos.length
                      ? Stack(fit: StackFit.expand, children: [
                          Image.file(Storage.photoFile(photos[i].fileName), fit: BoxFit.contain),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: IconButton.filledTonal(
                              tooltip: '사진 삭제',
                              iconSize: 18,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _removePhoto(photos[i]),
                            ),
                          ),
                        ])
                      : const Center(
                          child: Text('사진 없음', style: TextStyle(color: Colors.grey))),
                ),
              ),
            ]),
          ),
        ),
    ]);
  }
}
