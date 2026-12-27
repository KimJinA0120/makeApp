// 앱 시작점

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/lesson_list_screen.dart';
import 'services/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Storage.init();
  runApp(const PhotoProofApp());
}

class PhotoProofApp extends StatelessWidget {
  const PhotoProofApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '교육 사진 증빙',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      // 날짜·시간 고르기 창을 한국어로
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const LessonListScreen(),
    );
  }
}
