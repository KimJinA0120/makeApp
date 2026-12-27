// 수업 1건과 사진, 교시 규칙을 담은 데이터 모델

/// 교시 정의 (시작·종료는 하루 중 '분'으로 저장: 9시 30분 = 570)
class Period {
  final int no;
  final int start;
  final int end;
  const Period(this.no, this.start, this.end);

  String get label => '$no교시 (${formatHm(start)}~${formatHm(end)})';
}

const periods = [
  Period(1, 9 * 60 + 30, 12 * 60),
  Period(2, 13 * 60, 15 * 60 + 30),
  Period(3, 15 * 60 + 30, 18 * 60),
  Period(4, 19 * 60, 21 * 60 + 30),
];

Period periodOf(int no) => periods.firstWhere((p) => p.no == no);

/// 현재 시각으로 교시 자동 선택
/// 09:30 이전 → 1교시, 쉬는 시간(12~13시, 18~19시) → 다음 교시, 21:30 이후 → 4교시
int autoPeriod(DateTime now) {
  final m = now.hour * 60 + now.minute;
  if (m < 12 * 60) return 1;
  if (m < 15 * 60 + 30) return 2;
  if (m < 18 * 60) return 3;
  return 4;
}

/// 분 → "09:30"
String formatHm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

const rooms = ['201호', '202호', '203호', '204호', '205호', '206호', '207호', '208호'];

const maxPhotos = 3;

/// 사진 1장. 파일은 앱 폴더/photos 안에 있고, 여기엔 파일 이름만 저장한다.
/// (iOS는 앱 업데이트 때 앱 폴더 경로가 바뀔 수 있어서, 전체 경로를 저장하면 안 됨)
class LessonPhoto {
  final String fileName;

  /// 촬영 시각 (EXIF → 파일 수정 시각 → 추가한 시각 순으로 정함)
  final DateTime takenAt;

  /// 추가한 순번. 촬영 시각이 같을 때 순서를 정함
  final int seq;

  LessonPhoto({required this.fileName, required this.takenAt, required this.seq});

  Map<String, dynamic> toJson() =>
      {'file': fileName, 'takenAt': takenAt.toIso8601String(), 'seq': seq};

  factory LessonPhoto.fromJson(Map<String, dynamic> j) => LessonPhoto(
        fileName: j['file'],
        takenAt: DateTime.parse(j['takenAt']),
        seq: j['seq'] ?? 0,
      );
}

class Lesson {
  String id;
  String instructor;
  String room;
  String course; // 선택 (빈 문자열 = 없음)
  String eduId; // 선택
  DateTime date; // 날짜만 사용
  int period;
  int? startMin; // 선택: 비우면 교시 시작 시각
  int? endMin; // 선택: 비우면 교시 종료 시각
  List<LessonPhoto> photos;

  Lesson({
    required this.id,
    required this.instructor,
    required this.room,
    this.course = '',
    this.eduId = '',
    required this.date,
    required this.period,
    this.startMin,
    this.endMin,
    List<LessonPhoto>? photos,
  }) : photos = photos ?? [];

  int get effectiveStart => startMin ?? periodOf(period).start;
  int get effectiveEnd => endMin ?? periodOf(period).end;

  /// 전·중·후 순서 = 촬영 시각순 (같으면 추가한 순서)
  List<LessonPhoto> get sortedPhotos {
    final list = [...photos];
    list.sort((a, b) {
      final c = a.takenAt.compareTo(b.takenAt);
      return c != 0 ? c : a.seq.compareTo(b.seq);
    });
    return list;
  }

  bool get photosIncomplete => photos.length < maxPhotos;

  Lesson copy() => Lesson.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'id': id,
        'instructor': instructor,
        'room': room,
        'course': course,
        'eduId': eduId,
        'date': dateKey(date),
        'period': period,
        'startMin': startMin,
        'endMin': endMin,
        'photos': photos.map((p) => p.toJson()).toList(),
      };

  factory Lesson.fromJson(Map<String, dynamic> j) => Lesson(
        id: j['id'],
        instructor: j['instructor'],
        room: j['room'],
        course: j['course'] ?? '',
        eduId: j['eduId'] ?? '',
        date: DateTime.parse(j['date']),
        period: j['period'],
        startMin: j['startMin'],
        endMin: j['endMin'],
        photos: (j['photos'] as List? ?? [])
            .map((p) => LessonPhoto.fromJson(Map<String, dynamic>.from(p)))
            .toList(),
      );
}

/// 목록·PDF 정렬 기준: 교시 → 시작 시각
int compareLessons(Lesson a, Lesson b) {
  final c = a.period.compareTo(b.period);
  return c != 0 ? c : a.effectiveStart.compareTo(b.effectiveStart);
}

// ---- 날짜 표시 도우미 ----

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String dateKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// "11/3 (월)"
String formatMdWeek(DateTime d) => '${d.month}/${d.day} (${_weekdays[d.weekday - 1]})';
