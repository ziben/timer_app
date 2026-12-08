import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'core/navigation/app_tab_controller.dart';
import 'providers/records_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/timer_provider.dart';
import 'screens/home_screen.dart';
import 'services/database_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 在桌面平台上初始化 sqflite_ffi
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // 并行预热数据库与本地偏好实例，降低冷启动阻塞
  await Future.wait([
    DatabaseService.instance.database,
    SharedPreferences.getInstance(),
  ]);

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppTabController()),
        ChangeNotifierProvider(
          create: (_) => ThemeProvider()..loadPreferences(),
        ),
        ChangeNotifierProvider(
          create: (_) => RecordsProvider()..loadAll(),
        ),
        ChangeNotifierProxyProvider<RecordsProvider, TimerProvider>(
          create: (ctx) {
            final recordsProvider = ctx.read<RecordsProvider>();
            return TimerProvider(
              onRecordInserted: recordsProvider.ingestSavedRecord,
            )..loadPreferences();
          },
          update: (_, recordsProvider, timerProvider) {
            final provider =
                timerProvider ?? (TimerProvider()..loadPreferences());
            provider.setOnRecordInserted(recordsProvider.ingestSavedRecord);
            return provider;
          },
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: '计时器应用',
            theme: buildAppTheme(),
            darkTheme: buildDarkAppTheme(),
            themeMode: themeProvider.themeMode,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [
              Locale('zh', 'CN'),
              Locale('en', 'US'),
            ],
            locale: const Locale('zh', 'CN'),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
