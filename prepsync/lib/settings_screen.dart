// lib/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _notificationsEnabled = true;
  bool _darkModeEnabled = false;
  bool _biometricEnabled = false;

  final Color primaryNavy = const Color(0xFF0A2540);
  final Color accentCyan = const Color(0xFF00D4FF);
  final Color bgWhite = const Color(0xFFF8F9FC);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        title: Text("Settings", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        backgroundColor: primaryNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _sectionHeader("App Preferences"),
          _buildSwitchTile(
            title: "Dark Mode", 
            subtitle: "Switch to dark theme",
            icon: Icons.dark_mode_outlined,
            value: _darkModeEnabled,
            onChanged: (val) {
              setState(() => _darkModeEnabled = val);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Theme update coming in next version!"), duration: Duration(seconds: 1)),
              );
            },
          ),
          _buildSwitchTile(
            title: "Notifications", 
            subtitle: "Receive daily study reminders",
            icon: Icons.notifications_active_outlined,
            value: _notificationsEnabled,
            onChanged: (val) => setState(() => _notificationsEnabled = val),
          ),

          const SizedBox(height: 25),
          _sectionHeader("Security"),
          _buildSwitchTile(
            title: "Biometric Login", 
            subtitle: "Use fingerprint to login",
            icon: Icons.fingerprint,
            value: _biometricEnabled,
            onChanged: (val) => setState(() => _biometricEnabled = val),
          ),
          _buildActionTile(
            title: "Change Password", 
            icon: Icons.lock_outline, 
            onTap: () {
               ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Password reset link sent to email.")));
            }
          ),

          const SizedBox(height: 25),
          _sectionHeader("Data & Storage"),
          _buildActionTile(
            title: "Clear App Cache", 
            icon: Icons.cleaning_services_outlined, 
            onTap: () {
               ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Cache cleared successfully.")));
            }
          ),

          const SizedBox(height: 25),
          _sectionHeader("About"),
          _buildInfoTile("Version", "1.0.0 (Beta)"),
          _buildInfoTile("Developer", "Team PrepSync"),
          _buildActionTile(
            title: "Privacy Policy", 
            icon: Icons.privacy_tip_outlined, 
            onTap: () {}
          ),

          const SizedBox(height: 40),
          Center(
            child: Text(
              "PrepSync © 2026",
              style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 12),
            ),
          )
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 5),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.poppins(
          fontSize: 12, 
          fontWeight: FontWeight.bold, 
          color: primaryNavy.withOpacity(0.6),
          letterSpacing: 1.2
        ),
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title, 
    required String subtitle, 
    required IconData icon, 
    required bool value, 
    required Function(bool) onChanged
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.grey.shade100, blurRadius: 5, offset: const Offset(0, 2))],
      ),
      child: SwitchListTile(
        activeColor: accentCyan,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
        secondary: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: primaryNavy.withOpacity(0.05), shape: BoxShape.circle),
          child: Icon(icon, color: primaryNavy),
        ),
        title: Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16)),
        subtitle: Text(subtitle, style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey)),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildActionTile({required String title, required IconData icon, required VoidCallback onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.grey.shade100, blurRadius: 5, offset: const Offset(0, 2))],
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: primaryNavy.withOpacity(0.05), shape: BoxShape.circle),
          child: Icon(icon, color: primaryNavy),
        ),
        title: Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
      ),
    );
  }

  Widget _buildInfoTile(String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.grey.shade100, blurRadius: 5, offset: const Offset(0, 2))],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
        title: Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w500, fontSize: 14, color: Colors.grey[700])),
        trailing: Text(value, style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 14, color: primaryNavy)),
      ),
    );
  }
}