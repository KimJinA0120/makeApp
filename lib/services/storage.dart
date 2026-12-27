// 폰 안 저장소
// - 수업 목록·강사 이름·최근 교육과정명: shared_preferences (JSON 글자로 저장)
// - 사진: 앱 문서 폴더/photos 안의 JPEG 파일
//
// DB(sqflite) 대신 shared_preferences를 쓴 이유:
// 한 달 동안 수업이 많아야 수십 건이라, 목록 전체를 한 번에 읽고 쓰는 게 가장 단순하다.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/lesson.dart';

class Storage {
  static late SharedPreferences _prefs;
  static late Directory photoDir;

  static const _kLessons = 'lessons';
  static const _kInstructor = 'instructor';
  static const _kRecentCourses = 'recentCourses';

  /// 앱 시작 때 한 번 호출
  static Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final docs = await getApplicationDocumentsDirectory();
    photoDir = Directory(p.join(docs.path, 'photos'));
    await photoDir.create(recursive: true);
    await cleanupPhotos();
  }

  static File photoFile(String fileName) => File(p.join(photoDir.path, fileName));

  // ---- 수업 ----

  static List<Lesson> loadLessons() {
    final raw = _prefs.getString(_kLessons);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Lesson.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> _saveAll(List<Lesson> lessons) =>
      _prefs.setString(_kLessons, jsonEncode(lessons.map((l) => l.toJson()).toList()));

  static Future<void> saveLesson(Lesson lesson) async {
    final all = loadLessons();
    final i = all.indexWhere((l) => l.id == lesson.id);
    if (i >= 0) {
      all[i] = lesson;
    } else {
      all.add(lesson);
    }
    await _saveAll(all);
    await cleanupPhotos();
  }

  static Future<void> deleteLesson(String id) async {
    await _saveAll(loadLessons()..removeWhere((l) => l.id == id));
    await cleanupPhotos();
  }

  /// 어느 수업에도 없는 사진 파일을 지움
  /// (수정 화면에서 지운 사진, 저장하지 않고 나간 사진 등)
  /// 화면마다 따로 지우는 것보다 여기 한 곳에서 정리하는 게 단순하고 실수가 적다.
  static Future<void> cleanupPhotos() async {
    final used = loadLessons().expand((l) => l.photos).map((ph) => ph.fileName).toSet();
    await for (final f in photoDir.list()) {
      if (f is File && !used.contains(p.basename(f.path))) {
        await f.delete();
      }
    }
  }

  // ---- 강사 이름 · 최근 교육과정명 ----

  static String get instructor => _prefs.getString(_kInstructor) ?? '';
  static Future<void> setInstructor(String name) => _prefs.setString(_kInstructor, name);

  static List<String> get recentCourses => _prefs.getStringList(_kRecentCourses) ?? [];

  /// 최근 교육과정명: 최근 것이 맨 앞, 최대 5개
  static Future<void> addRecentCourse(String course) async {
    if (course.isEmpty) return;
    final list = [course, ...recentCourses.where((c) => c != course)].take(5).toList();
    await _prefs.setStringList(_kRecentCourses, list);
  }
}
