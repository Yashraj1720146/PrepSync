import 'package:flutter/material.dart';
import 'package:prepsync/splash_screen.dart'; 
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart'; 
import 'package:google_fonts/google_fonts.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const PrepSyncApp());
}

class PrepSyncApp extends StatelessWidget {
  const PrepSyncApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PrepSync',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // PROFESSIONAL COLOR PALETTE
        primaryColor: const Color(0xFF0A2540), // Deep Navy
        scaffoldBackgroundColor: const Color(0xFFF8F9FC), // Off-White
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0A2540),
          primary: const Color(0xFF0A2540),
          secondary: const Color(0xFF00D4FF), // Electric Cyan
        ),
        useMaterial3: true,
        // Global Font
        textTheme: GoogleFonts.poppinsTextTheme(
          Theme.of(context).textTheme,
        ),
        // Better App Bar Theme
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0A2540),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}