import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:prepsync/api_config.dart';

class WorkplaceCommunicationScreen extends StatefulWidget {
  final int userId;
  const WorkplaceCommunicationScreen({super.key, required this.userId});

  @override
  State<WorkplaceCommunicationScreen> createState() => _WorkplaceCommunicationScreenState();
}

class _WorkplaceCommunicationScreenState extends State<WorkplaceCommunicationScreen> {
  final TextEditingController _responseController = TextEditingController();
  final TextEditingController _subjectController = TextEditingController(); 
  
  final List<int> _sessionScores = [];
  bool _isLoading = true;
  bool _isAnalyzing = false;
  bool _isFinished = false; 
  
  List<dynamic> _scenarios = [];
  List<dynamic> _history = [];
  Map<String, dynamic>? _feedbackData;
  Map<String, dynamic>? _toneData; 
  int _currentIndex = 0;
  double _finalAverage = 0.0;

  @override
  void initState() {
    super.initState();
    _fetchScenarios();
  }

  Future<void> _fetchScenarios() async {
    try {
      final res = await http.get(Uri.parse('$baseUrl/generate-scenarios'));
      if (res.statusCode == 200) {
        if (mounted) {
          final data = json.decode(res.body);
          setState(() {
            _scenarios = data['scenarios'] ?? [];
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _checkTone() async {
    if (_responseController.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();

    try {
      final res = await http.post(
        Uri.parse('$baseUrl/analyze-tone'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'text': _responseController.text}),
      );
      
      if (res.statusCode == 200) {
        setState(() {
          _toneData = json.decode(res.body);
        });
      }
    } catch (e) {
      print("Tone error: $e");
    }
  }

  Future<void> _submitResponse() async {
    if (_responseController.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();

    setState(() => _isAnalyzing = true);
    
    final currentScenario = _scenarios[_currentIndex];
    String title = currentScenario['title']?.toString() ?? "Scenario";
    String type = currentScenario['type']?.toString().toLowerCase() ?? "chat";

    String fullResponse = _responseController.text;
    if (type == 'email') {
        fullResponse = "Subject: ${_subjectController.text}\n\nBody: $fullResponse";
    }

    try {
      final res = await http.post(
        Uri.parse('$baseUrl/analyze-communication'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'user_id': widget.userId,
          'scenario_title': title,
          'user_response': fullResponse,
          'is_final': false,
        }),
      );
      
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (mounted) {
          setState(() {
            _feedbackData = data;
            int score = 0;
            if (data['score'] != null) {
                if (data['score'] is int) score = data['score'];
                else if (data['score'] is double) score = (data['score'] as double).toInt();
                else if (data['score'] is String) score = int.tryParse(data['score']) ?? 0;
            }
            _sessionScores.add(score);
            _isAnalyzing = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _processFinish() async {
    double avg = _sessionScores.isEmpty 
        ? 0 
        : _sessionScores.reduce((a, b) => a + b) / _sessionScores.length;
    
    setState(() {
      _finalAverage = avg * 10; 
      _isLoading = true; 
    });

    try {
      await http.post(
        Uri.parse('$baseUrl/analyze-communication'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'user_id': widget.userId,
          'is_final': true,
          'session_average': avg
        }),
      );
      
      final histRes = await http.get(Uri.parse('$baseUrl/communication-history/${widget.userId}'));
      if (histRes.statusCode == 200) {
        if (mounted) {
          setState(() {
            _history = json.decode(histRes.body);
            _isFinished = true; 
            _isLoading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  BoxDecoration _darkForestGradient() {
    return const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF04140D), Color(0xFF092B1E), Color(0xFF0E3E2B)], 
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF04140D), // White space fix
        body: Container(
          width: MediaQuery.of(context).size.width, // White space fix
          height: MediaQuery.of(context).size.height, // White space fix
          decoration: _darkForestGradient(),
          child: const Center(child: CircularProgressIndicator(color: Colors.greenAccent)),
        ),
      );
    }

    if (_isFinished) {
      return _buildResultsView();
    }

    final scenario = (_scenarios.isNotEmpty && _currentIndex < _scenarios.length)
        ? _scenarios[_currentIndex] 
        : {'title': 'Error', 'description': 'Loading error', 'type': 'chat'};
    
    String title = scenario['title']?.toString() ?? "Untitled Scenario";
    String description = scenario['description']?.toString() ?? "No description.";
    String type = scenario['type']?.toString().toLowerCase() ?? "chat";
    bool isEmail = type == 'email';

    return Scaffold(
      backgroundColor: const Color(0xFF04140D), // White space fix
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text("Workplace Comm.", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        width: MediaQuery.of(context).size.width, // White space fix
        height: MediaQuery.of(context).size.height, // White space fix
        decoration: _darkForestGradient(),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                        Text("Scenario ${_currentIndex + 1} of 5", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white70)),
                        Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.15), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.greenAccent.withOpacity(0.5))),
                            child: Text(isEmail ? "📧 Email Task" : "💬 Chat Task", style: GoogleFonts.poppins(color: Colors.greenAccent, fontWeight: FontWeight.bold, fontSize: 12))
                        )
                    ]
                ),
                const SizedBox(height: 15),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (_currentIndex + 1) / 5,
                    backgroundColor: Colors.white10,
                    color: Colors.greenAccent,
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 30),
                
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.greenAccent.withOpacity(0.3)),
                    boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: const Offset(0, 5))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.assignment, color: Colors.greenAccent, size: 20),
                          const SizedBox(width: 10),
                          Expanded(child: Text(title, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white))),
                        ],
                      ),
                      const SizedBox(height: 15),
                      Text(description, style: GoogleFonts.poppins(fontSize: 15, height: 1.5, color: Colors.white70)),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                
                if (isEmail)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 15),
                        child: TextField(
                            controller: _subjectController,
                            enabled: _feedbackData == null,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                                prefixText: "Subject: ",
                                prefixStyle: const TextStyle(fontWeight: FontWeight.bold, color: Colors.greenAccent),
                                filled: true,
                                fillColor: Colors.black45,
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.greenAccent)),
                            ),
                        ),
                    ),
                
                TextField(
                  controller: _responseController, 
                  maxLines: isEmail ? 8 : 4, 
                  enabled: _feedbackData == null,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: isEmail ? "Write your professional email body here..." : "Type your chat message...",
                    hintStyle: const TextStyle(color: Colors.white38),
                    filled: true,
                    fillColor: Colors.black45,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.greenAccent)),
                  )
                ),
                
                if (_feedbackData == null)
                    Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                            onPressed: _checkTone, 
                            icon: const Icon(Icons.psychology, color: Colors.greenAccent), 
                            label: const Text("Check Tone", style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold))
                        ),
                    ),
                
                if (_toneData != null && _feedbackData == null)
                    Container(
                        margin: const EdgeInsets.only(bottom: 20),
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.greenAccent.withOpacity(0.3))),
                        child: Row(
                            children: [
                                const Icon(Icons.radar, color: Colors.greenAccent),
                                const SizedBox(width: 15),
                                Expanded( 
                                    child: Text(
                                        "Detected Tone: ${_toneData!['tone']?.toString() ?? 'Unknown'}", 
                                        style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)
                                    )
                                )
                            ]
                        ),
                    ),

                const SizedBox(height: 10),
                
                if (_feedbackData == null)
                  SizedBox(
                    height: 55,
                    child: ElevatedButton(
                      onPressed: _isAnalyzing ? null : _submitResponse,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.greenAccent, 
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                        elevation: 5,
                      ),
                      child: _isAnalyzing 
                          ? const SizedBox(width: 25, height: 25, child: CircularProgressIndicator(color: Colors.black, strokeWidth: 3)) 
                          : Text("ANALYZE RESPONSE", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 1.2)),
                    ),
                  ),
                  
                if (_feedbackData != null) ...[
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.05), 
                      borderRadius: BorderRadius.circular(20), 
                      border: Border.all(color: Colors.greenAccent)
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text("AI Score", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.white70)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                              child: Text("${_feedbackData!['score']}/10", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.greenAccent)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Text("Feedback:", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
                        const SizedBox(height: 5),
                        Text("${_feedbackData!['feedback']?.toString() ?? 'No feedback'}", style: const TextStyle(color: Colors.white70, height: 1.5)),
                        
                        const Padding(padding: EdgeInsets.symmetric(vertical: 15), child: Divider(color: Colors.white24)),
                        
                        Text("Suggested Improvement:", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.greenAccent)),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.white10)),
                          child: Text(_feedbackData!['better_version']?.toString() ?? '', style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 30),
                  
                  SizedBox(
                    height: 55,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_currentIndex < (_scenarios.length - 1)) {
                          setState(() {
                            _currentIndex++;
                            _responseController.clear();
                            _subjectController.clear();
                            _feedbackData = null;
                            _toneData = null;
                          });
                        } else {
                          _processFinish();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white12, 
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: const BorderSide(color: Colors.white24)),
                      ),
                      child: Text(_currentIndex < (_scenarios.length - 1) ? "NEXT SCENARIO" : "FINISH & VIEW RESULTS", style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                    ),
                  )
                ]
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultsView() {
    String encouragement = _finalAverage >= 80 ? "Excellent Professionalism!" : "Keep Practicing!";

    return Scaffold(
      backgroundColor: const Color(0xFF04140D), // White space fix
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text("Session Summary", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Container(
        width: MediaQuery.of(context).size.width, // White space fix
        height: MediaQuery.of(context).size.height, // White space fix
        decoration: _darkForestGradient(),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(25),
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.greenAccent.withOpacity(0.1)),
                  child: const Icon(Icons.stars_rounded, size: 90, color: Colors.greenAccent),
                ),
                const SizedBox(height: 20),
                Text("Average Session Score", style: GoogleFonts.poppins(fontSize: 18, color: Colors.white70)),
                Text("${_finalAverage.toStringAsFixed(0)}%", style: GoogleFonts.poppins(fontSize: 65, fontWeight: FontWeight.bold, color: Colors.white)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                  decoration: BoxDecoration(color: Colors.greenAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
                  child: Text(encouragement, style: GoogleFonts.poppins(fontSize: 14, color: Colors.greenAccent, fontWeight: FontWeight.bold)),
                ),
                
                const SizedBox(height: 50),
                
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text("Recent History", style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                ),
                const SizedBox(height: 15),
                
                _history.isEmpty 
                  ? const Text("No history found.", style: TextStyle(color: Colors.white54))
                  : ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _history.length,
                      itemBuilder: (ctx, index) {
                        final item = _history[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 15),
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.white10)
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 25,
                                backgroundColor: Colors.greenAccent.withOpacity(0.2),
                                child: Text("${item['score'] ?? 0}%", style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.greenAccent)),
                              ),
                              const SizedBox(width: 15),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Workplace Session", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 16)),
                                  const SizedBox(height: 4),
                                  Text("${item['date'] ?? ''} • ${item['time'] ?? ''}", style: const TextStyle(color: Colors.white54, fontSize: 13)),
                                ],
                              )
                            ],
                          ),
                        );
                      },
                    ),
                const SizedBox(height: 40),
                
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: () {
                        Navigator.pop(context); // Go back to Dashboard
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.greenAccent,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      elevation: 8,
                    ),
                    child: Text("BACK TO DASHBOARD", style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}