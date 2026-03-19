import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:prepsync/login_screen.dart';
import 'package:prepsync/dashboard_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    // 1. Wait for animation (2 seconds) to show branding
    await Future.delayed(const Duration(seconds: 2));

    // 2. Check if user is logged in
    final prefs = await SharedPreferences.getInstance();
    final int? userId = prefs.getInt('userId');

    if (mounted) {
      if (userId != null) {
        // User Found -> Go directly to Dashboard
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => DashboardScreen(userId: userId)),
        );
      } else {
        // No User -> Go to Login
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Using your new Primary Navy Color
      backgroundColor: const Color(0xFF0A2540), 
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Logo Icon with a subtle background
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.1),
              ),
              child: const Icon(Icons.psychology, color: Colors.white, size: 80),
            ),
            const SizedBox(height: 20),
            Text(
              'PrepSync',
              style: GoogleFonts.poppins(
                fontSize: 40,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Unlock Your Future.',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 50),
            // Loading Indicator in your secondary Cyan color
            const CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00D4FF)), 
            ),
          ],
        ),
      ),
    );
  }
}