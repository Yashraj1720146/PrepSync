import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:prepsync/api_config.dart';
import 'package:prepsync/edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  final int userId;
  const ProfileScreen({super.key, required this.userId});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _profileData;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    setState(() => _isLoading = true);
    try {
      final res = await http.get(Uri.parse('$baseUrl/profile/${widget.userId}'));
      if (res.statusCode == 200) {
        setState(() {
          _profileData = json.decode(res.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        title: Text("My Profile", style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF0A2540),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF0A2540))) 
        : RefreshIndicator(
            onRefresh: _fetchProfile,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 55,
                    backgroundColor: Color(0xFF0A2540),
                    child: Icon(Icons.person, size: 55, color: Colors.white),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    _profileData?['name'] ?? "User",
                    style: GoogleFonts.poppins(fontSize: 26, fontWeight: FontWeight.bold, color: const Color(0xFF0A2540)),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _profileData?['headline'] ?? "Aspiring Engineer",
                    style: GoogleFonts.poppins(color: Colors.blueGrey, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 30),
                  
                  _buildInfoCard(Icons.school_outlined, "Education", _profileData?['education'] ?? "N/A"),
                  _buildInfoCard(Icons.location_on_outlined, "Location", _profileData?['city'] ?? "N/A"),
                  _buildInfoCard(Icons.code_rounded, "Top Skills", _profileData?['skills'] ?? "No skills listed yet"),
                  
                  const SizedBox(height: 35),
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        // Navigate to Edit Screen and wait for the result
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => EditProfileScreen(
                            userId: widget.userId, 
                            currentData: _profileData ?? {}
                          )),
                        );
                        // If result is true, it means user saved data, so we refresh the profile
                        if (result == true) _fetchProfile();
                      },
                      icon: const Icon(Icons.edit_note_rounded, color: Colors.white),
                      label: Text("EDIT PROFILE", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0A2540),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))
                      ),
                    ),
                  )
                ],
              ),
            ),
          ),
    );
  }

  Widget _buildInfoCard(IconData icon, String title, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4))],
        border: Border.all(color: Colors.grey.shade100),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFF0A2540).withOpacity(0.05), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: const Color(0xFF0A2540), size: 24),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black87)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}