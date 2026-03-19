import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:percent_indicator/percent_indicator.dart';
import 'dart:convert';
import 'dart:io';
import 'package:prepsync/api_config.dart';

class ResumeAnalyzerScreen extends StatefulWidget {
  final int userId;
  const ResumeAnalyzerScreen({required this.userId, super.key});

  @override
  State<ResumeAnalyzerScreen> createState() => _ResumeAnalyzerScreenState();
}

class _ResumeAnalyzerScreenState extends State<ResumeAnalyzerScreen> {
  bool _isLoading = false;
  File? _selectedFile;
  String _fileName = "";
  Map<String, dynamic>? _result;
  final TextEditingController _roleController = TextEditingController(text: "Software Engineer");

  Future<void> _pickPDF() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result != null) {
        setState(() {
          _selectedFile = File(result.files.single.path!);
          _fileName = result.files.single.name;
          _result = null;
        });
      }
    } catch (e) {
      print("File picker error: $e");
    }
  }

  Future<void> _analyzeResume() async {
    if (_selectedFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please upload a resume first.")));
      return;
    }

    setState(() => _isLoading = true);

    try {
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/analyze-resume'));
      
      request.files.add(await http.MultipartFile.fromPath('resume', _selectedFile!.path));
      request.fields['role'] = _roleController.text;
      request.fields['user_id'] = widget.userId.toString(); 

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() => _result = data);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Analysis failed: ${response.body}")));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Connection error. Check backend.")));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // --- SAFETY FUNCTION: Extracts Lists gracefully ---
  List<String> _getSafeList(dynamic listData) {
    if (listData == null) return [];
    
    try {
      if (listData is List) return listData.map((e) => e.toString()).toList();
      if (listData is String) return [listData];
      if (listData is Map) {
        return listData.entries.map((e) => "${e.key}: ${e.value}").toList();
      }
    } catch (e) {
      return ["Error parsing data."];
    }
    return [];
  }

  // --- SAFETY FUNCTION: SCORE ---
  double _getSafeScore(dynamic scoreData) {
    if (scoreData == null) return 0.0;
    if (scoreData is int) return scoreData.toDouble();
    if (scoreData is double) return scoreData;
    if (scoreData is String) {
      String clean = scoreData.replaceAll(RegExp(r'[^0-9.]'), '');
      return double.tryParse(clean) ?? 0.0;
    }
    return 0.0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF020C1B), // White space fix: Matches your gradient's top color
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text("Resume Check", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        width: MediaQuery.of(context).size.width, // White space fix: Stretch to full width
        height: MediaQuery.of(context).size.height, // White space fix: Stretch to full height
        // DEEP BLUE & CYAN THEME BACKGROUND
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF020C1B), Color(0xFF0A192F), Color(0xFF112240)], 
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text("Target Role:", style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 10),
                TextField(
                  controller: _roleController,
                  style: GoogleFonts.poppins(color: Colors.white),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.05),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide(color: Colors.cyanAccent.withOpacity(0.5))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white12)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.cyanAccent, width: 2)),
                    hintText: "e.g. Data Analyst, Frontend Developer",
                    hintStyle: const TextStyle(color: Colors.white38),
                  ),
                ),
                const SizedBox(height: 25),
                
                // FILE UPLOAD CARD
                Container(
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.cyanAccent.withOpacity(0.3)),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_upload_outlined, size: 55, color: Colors.cyanAccent),
                      const SizedBox(height: 15),
                      Text(
                        _fileName.isEmpty ? "No PDF Selected" : _fileName, 
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w500, color: Colors.white), 
                        textAlign: TextAlign.center
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _pickPDF,
                        icon: const Icon(Icons.folder_open),
                        label: const Text("Select Resume (PDF)"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.cyanAccent.withOpacity(0.1), 
                          foregroundColor: Colors.cyanAccent,
                          elevation: 0,
                          side: const BorderSide(color: Colors.cyanAccent),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 30),
                
                // ANALYZE BUTTON
                SizedBox(
                  height: 55,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _analyzeResume,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.cyanAccent,
                      foregroundColor: Colors.black, // High contrast text
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      elevation: 8,
                      shadowColor: Colors.cyanAccent.withOpacity(0.5)
                    ),
                    child: _isLoading 
                      ? const SizedBox(width: 25, height: 25, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 3))
                      : Text("RUN ATS ANALYSIS", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.5)),
                  ),
                ),

                const SizedBox(height: 40),

                // RESULTS SECTION
                if (_result != null) ...[
                  Divider(color: Colors.cyanAccent.withOpacity(0.3), thickness: 1.5),
                  const SizedBox(height: 20),
                  Center(
                    child: Text("ATS Score", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                  const SizedBox(height: 25),
                  
                  Center(
                    child: CircularPercentIndicator(
                      radius: 90.0,
                      lineWidth: 15.0,
                      percent: (_getSafeScore(_result!['score']) / 100).clamp(0.0, 1.0),
                      center: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text("${_getSafeScore(_result!['score']).toInt()}%", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 45, color: Colors.white)),
                          Text("Match", style: GoogleFonts.poppins(color: Colors.cyanAccent, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      progressColor: Colors.cyanAccent,
                      backgroundColor: Colors.white10,
                      circularStrokeCap: CircularStrokeCap.round,
                      animation: true,
                      animationDuration: 1200,
                    ),
                  ),
                  
                  const SizedBox(height: 40),

                  // POSITIVE POINTS (STRENGTHS)
                  if (_getSafeList(_result!['strengths']).isNotEmpty) ...[
                    Text("🌟 Resume Strengths", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.greenAccent)),
                    const SizedBox(height: 15),
                    ..._getSafeList(_result!['strengths']).map((point) => 
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.check_circle, color: Colors.greenAccent, size: 22),
                            const SizedBox(width: 12),
                            Expanded(child: Text(point, style: GoogleFonts.poppins(fontSize: 14, color: Colors.white70))),
                          ],
                        ),
                      )
                    ),
                    const SizedBox(height: 25),
                  ],

                  // NEGATIVE POINTS (IMPROVEMENTS)
                  if (_getSafeList(_result!['improvements']).isNotEmpty) ...[
                    Text("🛠️ Areas for Improvement", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.orangeAccent)),
                    const SizedBox(height: 15),
                    ..._getSafeList(_result!['improvements']).map((point) => 
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.build_circle, color: Colors.orangeAccent, size: 22),
                            const SizedBox(width: 12),
                            Expanded(child: Text(point, style: GoogleFonts.poppins(fontSize: 14, color: Colors.white70))),
                          ],
                        ),
                      )
                    ),
                  ],

                  // FALLBACK (If backend still sends the old 'feedback' list)
                  if (_getSafeList(_result!['feedback']).isNotEmpty && _getSafeList(_result!['strengths']).isEmpty) ...[
                    Text("📝 General Feedback", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.cyanAccent)),
                    const SizedBox(height: 15),
                    ..._getSafeList(_result!['feedback']).map((point) => 
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.arrow_right_alt, color: Colors.cyanAccent, size: 24),
                            const SizedBox(width: 10),
                            Expanded(child: Text(point, style: GoogleFonts.poppins(fontSize: 14, color: Colors.white70))),
                          ],
                        ),
                      )
                    ),
                  ],

                  const SizedBox(height: 40),
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }
}