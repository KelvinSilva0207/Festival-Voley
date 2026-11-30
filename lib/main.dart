import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await StorageService.create();
  runApp(FestivalVoleyApp(storage: storage));
}

class FestivalVoleyApp extends StatelessWidget {
  const FestivalVoleyApp({super.key, this.storage});

  final StorageService? storage;

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF121212);
    const emerald = Color(0xFF2ECC71);
    const gold = Color(0xFFD4AF37);

    final colorScheme = ColorScheme.fromSeed(
      seedColor: emerald,
      brightness: Brightness.dark,
    ).copyWith(
      primary: emerald,
      onPrimary: const Color(0xFF06231A),
      secondary: gold,
      onSecondary: const Color(0xFF2A2100),
      surface: background,
      onSurface: const Color(0xFFF7F7F7),
      surfaceContainerHighest: const Color(0xFF242424),
      outline: const Color(0xFF3D3D3D),
    );

    final darkTheme = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(color: emerald, size: 28),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: emerald,
        foregroundColor: Color(0xFF06231A),
        extendedTextStyle: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: const Color(0xFF1B1B1B),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
          side: BorderSide(color: Color(0xFF333333)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: const Color(0xFF1C1C1C),
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 24,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFFEDEDED),
          fontSize: 18,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(20)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: const Color(0xFF242424),
        surfaceTintColor: Colors.transparent,
        textStyle: const TextStyle(color: Colors.white, fontSize: 18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: const Color(0xFF242424),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 18),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: emerald,
        linearTrackColor: Color(0xFF2B2B2B),
        linearMinHeight: 10,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: const BorderSide(color: emerald, width: 2),
        ),
        labelStyle: const TextStyle(color: Color(0xFFCFCFCF), fontSize: 18),
        hintStyle: const TextStyle(color: Color(0xFF8A8A8A), fontSize: 18),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: emerald,
          foregroundColor: const Color(0xFF06231A),
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: gold,
          textStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 40,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
        headlineMedium: TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        titleLarge: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        bodyLarge: TextStyle(fontSize: 20, color: Color(0xFFEDEDED)),
        bodyMedium: TextStyle(fontSize: 18, color: Color(0xFFD9D9D9)),
        labelLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
      ),
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Festival Voley',
      themeMode: ThemeMode.dark,
      darkTheme: darkTheme,
      home: HomeScreen(storage: storage),
    );
  }
}
