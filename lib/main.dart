import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'providers/records_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/timer_provider.dart';
import 'screens/home_screen.dart';
import 'services/database_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 为中文区域设置初始化日期格式
  await initializeDateFormatting('zh_CN', null);

  // 在Windows/Linux/macOS桌面平台上初始化sqflite_ffi
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  await DatabaseService.instance.database;
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ThemeProvider()..loadPreferences(),
        ),
        ChangeNotifierProvider(
          create: (_) => RecordsProvider()..loadAll(),
        ),
        ChangeNotifierProxyProvider<RecordsProvider, TimerProvider>(
          create: (_) => TimerProvider()..loadPreferences(),
          update: (_, recordsProvider, timerProvider) {
            final provider =
                timerProvider ?? (TimerProvider()..loadPreferences());
            provider.setOnRecordSaved(
              () => recordsProvider.loadAll(silent: true),
            );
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
              Locale('zh', 'CN'), // Chinese
              Locale('en', 'US'), // English
            ],
            locale: const Locale('zh', 'CN'),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
