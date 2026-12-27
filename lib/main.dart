import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:erobot_ai/screens/home_screen.dart';
import 'package:erobot_ai/screens/personal_preview_screen.dart';
import 'package:erobot_ai/services/session_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Future<String>? session;
  var firebaseEnabled = false;
  try {
    await Firebase.initializeApp();
    session = SessionService.instance.ensureSession();
    firebaseEnabled = true;
  } on FirebaseException {
    debugPrint('Firebase is not configured; starting in personal preview mode.');
  } catch (error) {
    debugPrint('Firebase initialization failed; starting in personal preview mode: $error');
  }
  runApp(ErobotApp(session: session, firebaseEnabled: firebaseEnabled));
}

class ErobotApp extends StatelessWidget {
  const ErobotApp({
    super.key,
    required this.session,
    required this.firebaseEnabled,
  });

  final Future<String>? session;
  final bool firebaseEnabled;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'E.ROBOT AI PRO',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.system,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: firebaseEnabled && session != null
            ? HomeScreen(session: session!)
            : const PersonalPreviewScreen(),
      );

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    const cyan = Color(0xFF22D3EE);
    final scheme = ColorScheme.fromSeed(
      seedColor: cyan,
      brightness: brightness,
      surface: dark ? const Color(0xFF0F2537) : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          dark ? const Color(0xFF06121E) : const Color(0xFFF3F7FA),
      cardColor: dark ? const Color(0xFF0F2537) : Colors.white,
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xFF06121E) : const Color(0xFFF3F7FA),
        foregroundColor: dark ? Colors.white : const Color(0xFF0F172A),
        elevation: 0,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF06121E) : const Color(0xFFF8FAFC),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      ),
    );
  }
}
