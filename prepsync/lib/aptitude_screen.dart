import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:async';
import 'package:prepsync/api_config.dart';

class AptitudeScreen extends StatefulWidget {
  final int userId;
  const AptitudeScreen({super.key, required this.userId});

  @override
  State<AptitudeScreen> createState() => _AptitudeScreenState();
}

class _AptitudeScreenState extends State<AptitudeScreen> {
  // --- STATE VARIABLES ---
  bool _isLoading = false;
  bool _isQuizActive = false;
  bool _isResultActive = false;

  // Selection State
  String _selectedCategory = "General"; 
  String _selectedTopic = "";
  String _selectedDifficulty = "Intermediate";

  // Quiz State
  List<dynamic> _questions = [];
  int _currentQuestionIndex = 0;
  Map<int, int> _userAnswers = {}; 
  Map<int, bool> _hintsUsed = {}; 
  int _timerSeconds = 60;
  Timer? _timer;

  // Result State
  double _finalScore = 0.0;
  
  // --- TOPIC LISTS ---
  final List<String> _generalTopics = [
    "Quantitative Aptitude", "Logical Reasoning", "Verbal Ability"
  ];
  final List<String> _technicalTopics = [
    "Programming Logic", "Data Structures", "Core CS", "SQL & Database"
  ];

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // --- LOGIC: START QUIZ ---
  Future<void> _startQuiz(String topic) async {
    setState(() {
      _selectedTopic = topic;
      _isLoading = true;
    });

    try {
      final res = await http.post(
        Uri.parse('$baseUrl/generate-aptitude'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'category': _selectedCategory,
          'topic': _selectedTopic,
          'difficulty': _selectedDifficulty
        }),
      );

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        setState(() {
          _questions = data['questions'];
          _isQuizActive = true;
          _isLoading = false;
          _currentQuestionIndex = 0;
          _userAnswers.clear();
          _hintsUsed.clear();
          _startTimer();
        });
      } else {
        _showError("Failed to generate questions. Server busy?");
      }
    } catch (e) {
      _showError("Connection Error: $e");
    }
  }

  void _showError(String msg) {
    if (mounted) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.redAccent));
    }
  }

  void _startTimer() {
    _timerSeconds = 60; 
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_timerSeconds > 0) {
        setState(() => _timerSeconds--);
      } else {
        _nextQuestion(); 
      }
    });
  }

  void _nextQuestion() {
    if (_currentQuestionIndex < _questions.length - 1) {
      setState(() {
        _currentQuestionIndex++;
      });
      _startTimer(); 
    } else {
      _submitQuiz();
    }
  }

  Future<void> _submitQuiz() async {
    _timer?.cancel();
    
    double totalScore = 0;
    for (int i = 0; i < _questions.length; i++) {
      int correct = _questions[i]['correct_index'];
      if (_userAnswers[i] == correct) {
        totalScore += 1.0;
        if (_hintsUsed[i] == true) {
          totalScore -= 0.5;
        }
      }
    }

    setState(() {
      _finalScore = totalScore < 0 ? 0 : totalScore; 
      _isLoading = true;
    });

    try {
      await http.post(
        Uri.parse('$baseUrl/save-aptitude-score'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'user_id': widget.userId,
          'score': _finalScore,
          'total': _questions.length,
          'topic': _selectedTopic,
          'difficulty': _selectedDifficulty
        }),
      );
      
      setState(() {
        _isResultActive = true;
        _isQuizActive = false;
        _isLoading = false;
      });

    } catch (e) {
      print("Save Error: $e");
      setState(() {
        _isResultActive = true;
        _isQuizActive = false;
        _isLoading = false;
      });
    }
  }

  // --- NEW: EXIT WARNING DIALOG ---
  Future<bool> _showExitWarning() async {
    bool? exit = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A160A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.amberAccent)),
        title: Text("Quit Test?", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text("Are you sure you want to leave? Your progress will not be saved.", style: GoogleFonts.poppins(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false), // Stay
            child: const Text("Cancel", style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              _timer?.cancel();
              Navigator.of(context).pop(true); // Exit
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text("Quit"),
          ),
        ],
      ),
    );
    return exit ?? false;
  }

  BoxDecoration _darkBronzeGradient() {
    return const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1A0E08), Color(0xFF2A160A), Color(0xFF3E200C)], 
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFF1A0E08), // White space fix
        body: Container(
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height, // White space fix
          decoration: _darkBronzeGradient(),
          child: const Center(child: CircularProgressIndicator(color: Colors.amberAccent)),
        ),
      );
    }

    if (_isResultActive) return _buildResultScreen();
    if (_isQuizActive) return _buildQuizScreen();

    return _buildSelectionScreen();
  }

  Widget _buildSelectionScreen() {
    List<String> topics = _selectedCategory == "General" ? _generalTopics : _technicalTopics;

    return Scaffold(
      backgroundColor: const Color(0xFF1A0E08), // White space fix
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text("Aptitude Test", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height, // White space fix
        decoration: _darkBronzeGradient(),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: _categoryCard("General", Icons.psychology, _selectedCategory == "General")),
                    const SizedBox(width: 15),
                    Expanded(child: _categoryCard("Technical", Icons.computer, _selectedCategory == "Technical")),
                  ],
                ),
                const SizedBox(height: 35),
                
                Text("Select Difficulty", style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05), 
                    borderRadius: BorderRadius.circular(15), 
                    border: Border.all(color: Colors.amberAccent.withOpacity(0.5))
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedDifficulty,
                      dropdownColor: const Color(0xFF2A160A), 
                      icon: const Icon(Icons.keyboard_arrow_down, color: Colors.amberAccent),
                      isExpanded: true,
                      style: GoogleFonts.poppins(color: Colors.white, fontSize: 16),
                      items: ["Beginner", "Intermediate", "Advanced"].map((String val) {
                        return DropdownMenuItem(value: val, child: Text(val));
                      }).toList(),
                      onChanged: (val) => setState(() => _selectedDifficulty = val!),
                    ),
                  ),
                ),
                const SizedBox(height: 35),

                Text("Select Topic to Start", style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white70, fontSize: 16)),
                const SizedBox(height: 15),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 1.3,
                    crossAxisSpacing: 15,
                    mainAxisSpacing: 15,
                  ),
                  itemCount: topics.length,
                  itemBuilder: (ctx, index) {
                    return GestureDetector(
                      onTap: () => _startQuiz(topics[index]),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 8, offset: const Offset(0, 4))],
                          border: Border.all(color: Colors.amberAccent.withOpacity(0.3))
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.play_circle_fill, color: Colors.amberAccent, size: 35),
                            const SizedBox(height: 12),
                            Text(
                              topics[index], 
                              textAlign: TextAlign.center, 
                              style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13)
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _categoryCard(String title, IconData icon, bool isSelected) {
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = title),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: isSelected ? Colors.amberAccent : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(20),
          boxShadow: isSelected ? [BoxShadow(color: Colors.amberAccent.withOpacity(0.4), blurRadius: 10)] : [],
          border: Border.all(color: isSelected ? Colors.amberAccent : Colors.white10)
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? Colors.black : Colors.white54, size: 32),
            const SizedBox(height: 10),
            Text(title, style: GoogleFonts.poppins(color: isSelected ? Colors.black : Colors.white70, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  // --- IMPLEMENTED POPSCOPE FOR ACCIDENTAL BACK PRESS ---
  Widget _buildQuizScreen() {
    final q = _questions[_currentQuestionIndex];
    List<dynamic> options = q['options'];

    return PopScope(
      canPop: false, // Prevents default back button behavior
      onPopInvoked: (didPop) async {
        if (didPop) return;
        final shouldExit = await _showExitWarning();
        if (shouldExit && mounted) {
          Navigator.of(context).pop(); // Actually exit if they clicked "Quit"
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF1A0E08), // White space fix
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Text("Question ${_currentQuestionIndex + 1}/${_questions.length}", style: GoogleFonts.poppins(color: Colors.white)),
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 20),
                child: Text(
                  "$_timerSeconds s", 
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: _timerSeconds <= 10 ? Colors.redAccent : Colors.amberAccent)
                ),
              ),
            )
          ],
        ),
        body: Container(
          width: MediaQuery.of(context).size.width,
          height: MediaQuery.of(context).size.height, // White space fix
          decoration: _darkBronzeGradient(),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- SCROLLING FIX: The Question & Options are now scrollable ---
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(q['question'], style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white)),
                          
                          if (q['code_snippet'] != null)
                            Container(
                              margin: const EdgeInsets.symmetric(vertical: 20),
                              padding: const EdgeInsets.all(15),
                              width: double.infinity,
                              decoration: BoxDecoration(
                                color: Colors.black45, 
                                borderRadius: BorderRadius.circular(15), 
                                border: Border.all(color: Colors.white24)
                              ),
                              child: Text(q['code_snippet'], style: GoogleFonts.robotoMono(fontSize: 14, color: Colors.greenAccent)),
                            ),

                          const SizedBox(height: 30),

                          ...List.generate(options.length, (index) {
                            bool isSelected = _userAnswers[_currentQuestionIndex] == index;
                            return GestureDetector(
                              onTap: () => setState(() => _userAnswers[_currentQuestionIndex] = index),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 15),
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: isSelected ? Colors.amberAccent : Colors.white.withOpacity(0.05),
                                  border: Border.all(color: isSelected ? Colors.amberAccent : Colors.white24, width: 2),
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 14,
                                      backgroundColor: isSelected ? Colors.black : Colors.white24,
                                      child: Text(String.fromCharCode(65 + index), style: TextStyle(color: isSelected ? Colors.amberAccent : Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                                    ),
                                    const SizedBox(width: 15),
                                    Expanded(
                                      child: Text(
                                        options[index], 
                                        style: GoogleFonts.poppins(color: isSelected ? Colors.black : Colors.white, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal, fontSize: 15)
                                      )
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ),

                  // --- FIXED BOTTOM ROW: Buttons never get pushed off screen ---
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      if (_hintsUsed[_currentQuestionIndex] != true)
                        TextButton.icon(
                          onPressed: () {
                            setState(() => _hintsUsed[_currentQuestionIndex] = true);
                            showDialog(
                              context: context,
                              builder: (_) => AlertDialog(
                                backgroundColor: const Color(0xFF2A160A),
                                title: const Text("Hint (-0.5 Marks)", style: TextStyle(color: Colors.amberAccent)), 
                                content: Text(q['hint'], style: const TextStyle(color: Colors.white)), 
                                actions: [
                                  TextButton(onPressed: ()=>Navigator.pop(context), child: const Text("Got it", style: TextStyle(color: Colors.amberAccent)))
                                ]
                              )
                            );
                          },
                          icon: const Icon(Icons.lightbulb_outline, color: Colors.amberAccent),
                          label: const Text("Use Hint", style: TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold)),
                        ),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: _userAnswers.containsKey(_currentQuestionIndex) ? _nextQuestion : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.amberAccent,
                          foregroundColor: Colors.black,
                          disabledBackgroundColor: Colors.white12,
                          disabledForegroundColor: Colors.white38,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(horizontal: 35, vertical: 15),
                          elevation: 5,
                        ),
                        child: Text(
                          _currentQuestionIndex == _questions.length - 1 ? "SUBMIT" : "NEXT", 
                          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 1.2)
                        ),
                      )
                    ],
                  )
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFF1A0E08), // White space fix
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text("Test Results", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold)), 
        backgroundColor: Colors.transparent, 
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height, // White space fix
        decoration: _darkBronzeGradient(),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(Icons.emoji_events, size: 90, color: Colors.amberAccent),
                const SizedBox(height: 10),
                Text("${_finalScore.toStringAsFixed(1)} / ${_questions.length}", style: GoogleFonts.poppins(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white)),
                Text("Final Score", style: GoogleFonts.poppins(color: Colors.amberAccent, fontSize: 16, letterSpacing: 1.5)),
                const SizedBox(height: 30),
                Divider(color: Colors.amberAccent.withOpacity(0.3), thickness: 1.5),
                const SizedBox(height: 20),
                
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _questions.length,
                  itemBuilder: (ctx, index) {
                    final q = _questions[index];
                    int correct = q['correct_index'];
                    int? userAns = _userAnswers[index];
                    bool isCorrect = userAns == correct;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 20),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: isCorrect ? Colors.greenAccent.withOpacity(0.5) : Colors.redAccent.withOpacity(0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Q${index+1}: ${q['question']}", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 15)),
                          const SizedBox(height: 15),
                          
                          if (userAns != null)
                            Text("Your answer: ${q['options'][userAns]}", 
                                style: TextStyle(color: isCorrect ? Colors.greenAccent : Colors.redAccent, fontWeight: FontWeight.w600, fontSize: 14)),
                          
                          const SizedBox(height: 5),
                          Text("Correct answer: ${q['options'][correct]}", style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.w600, fontSize: 14)),
                          
                          const SizedBox(height: 15),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(10)
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.info_outline, color: Colors.amberAccent, size: 18),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text("Explanation: ${q['explanation']}", style: GoogleFonts.poppins(fontSize: 12, color: Colors.white70)),
                                ),
                              ],
                            ),
                          )
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 30),
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: () {
                        Navigator.pop(context); 
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amberAccent,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      elevation: 8,
                    ),
                    child: Text("BACK TO DASHBOARD", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 15, letterSpacing: 1.2)),
                  ),
                ),
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    );
  }
}