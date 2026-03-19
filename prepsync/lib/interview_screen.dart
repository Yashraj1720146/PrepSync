import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart'; // ADDED VIDEO PLAYER
import 'dart:convert';
import 'dart:math' as math;
import 'package:prepsync/api_config.dart';

class InterviewScreen extends StatefulWidget {
  final int? userId;
  const InterviewScreen({this.userId, super.key});

  @override
  State<InterviewScreen> createState() => _InterviewScreenState();
}

class _InterviewScreenState extends State<InterviewScreen> with TickerProviderStateMixin {
  late stt.SpeechToText _speech;
  late FlutterTts _flutterTts;
  
  late AnimationController _rippleController;
  
  // Video Controllers
  VideoPlayerController? _idleController;
  VideoPlayerController? _talkingController;
  bool _videosInitialized = false;
  
  bool _isListening = false;
  String _aiResponse = "Select a mode to begin your interview.";
  String _userTranscript = ""; 
  int _questionCount = 0;
  String _interviewType = "HR";
  bool _isSessionActive = false;
  bool _isInterviewFinished = false; 
  bool _isReviewingAnswer = false; 
  bool _isAiSpeaking = false;
  bool _isGeneratingReport = false;
  
  List<Map<String, String>> _history = [];
  final TextEditingController _roleController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
    _flutterTts = FlutterTts();
    
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _initVoiceFeatures();
    _initVideoPlayers(); // INITIALIZE VIDEOS
    
    _flutterTts.setStartHandler(() => setState(() => _isAiSpeaking = true));
    _flutterTts.setCompletionHandler(() => setState(() => _isAiSpeaking = false));
    _flutterTts.setCancelHandler(() => setState(() => _isAiSpeaking = false));
  }

  // --- LOGIC: INITIALIZE VIDEOS ---
  Future<void> _initVideoPlayers() async {
    try {
      _idleController = VideoPlayerController.asset('assets/videos/idle.mp4');
      _talkingController = VideoPlayerController.asset('assets/videos/talking.mp4');

      await Future.wait([
        _idleController!.initialize(),
        _talkingController!.initialize(),
      ]);

      // Loop infinitely and completely mute the videos!
      _idleController!.setLooping(true);
      _idleController!.setVolume(0.0);
      
      _talkingController!.setLooping(true);
      _talkingController!.setVolume(0.0);

      setState(() {
        _videosInitialized = true;
        _idleController!.play(); // Start idle state
      });
    } catch (e) {
      print("Video error: $e");
    }
  }

  void _initVoiceFeatures() async {
    await Permission.microphone.request();
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setPitch(1.0); // Normal human pitch
    await _flutterTts.setSpeechRate(0.5); 
  }

  void _startInterview(String type) {
    if (_roleController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a Job Role first!")),
      );
      return;
    }

    setState(() {
      _interviewType = type;
      _isSessionActive = true;
      _isInterviewFinished = false;
      _questionCount = 0;
      _history.clear();
      _userTranscript = "";
      _aiResponse = "Connecting to interviewer...";
    });
    
    _sendToAI(""); 
  }

  void _listen() async {
    if (_isInterviewFinished || _isReviewingAnswer) return;

    if (!_isListening) {
      bool available = await _speech.initialize(
        onError: (val) {
          print('onError: $val');
          setState(() => _isListening = false);
        },
        onStatus: (val) {
          if ((val == 'done' || val == 'notListening') && _userTranscript.isNotEmpty) {
            if (mounted && _isListening) {
               setState(() {
                 _isListening = false;
                 _isReviewingAnswer = true;
               });
            }
          }
        },
      );

      if (available) {
        setState(() {
          _isListening = true;
          _userTranscript = ""; 
        });
        _speech.listen(
          onResult: (val) {
            setState(() {
              _userTranscript = val.recognizedWords;
            });
          },
          localeId: "en_US",
          pauseFor: const Duration(seconds: 15), 
          listenFor: const Duration(minutes: 5), 
          cancelOnError: false,
          partialResults: true,
          listenMode: stt.ListenMode.dictation,
        );
      }
    } else {
      _speech.stop();
      setState(() {
        _isListening = false;
        if (_userTranscript.isNotEmpty) {
          _isReviewingAnswer = true;
        }
      });
    }
  }

  Future<void> _sendToAI(String message) async {
    setState(() => _isReviewingAnswer = false); 

    if (message.isNotEmpty) {
      _history.add({"role": "user", "content": message});
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/interview'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'message': message,
          'type': _interviewType,
          'role': _roleController.text, 
          'q_count': _questionCount,
          'history': _history
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['error_flag'] == true) {
            _showRoleError();
            return;
        }

        String reply = data['reply'];
        bool finished = data['is_finished'] ?? false; 
        
        setState(() {
          _aiResponse = reply;
          _questionCount = (data['q_count'] as int) > 10 ? 10 : data['q_count'];
          _history.add({"role": "assistant", "content": reply});
          _isInterviewFinished = finished;
          _userTranscript = ""; 
        });

        await _flutterTts.speak(reply);
      }
    } catch (e) {
      print("Error: $e");
      setState(() => _aiResponse = "Connection Error. Please check your internet.");
    }
  }

  Future<void> _generateReport() async {
    int actualAnswers = _history.where((m) => m['role'] == 'user').length;

    if (actualAnswers < 2) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          backgroundColor: const Color(0xFF2A0808),
          title: const Text("Evaluation Denied", style: TextStyle(color: Colors.white)),
          content: const Text("You have not answered enough questions to generate a meaningful report. Minimum 2 answers required.", style: TextStyle(color: Colors.white70)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK", style: TextStyle(color: Colors.pinkAccent))),
          ],
        )
      );
      return;
    }

    setState(() => _isGeneratingReport = true);
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/evaluate-interview'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'history': _history,
          'role': _roleController.text,
          'user_id': widget.userId
        }),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        _showReportCard(data);
      }
    } catch (e) {
      print("Report Error: $e");
    } finally {
      setState(() => _isGeneratingReport = false);
    }
  }

  void _showRoleError() {
      showDialog(
          context: context,
          builder: (context) => AlertDialog(
              title: const Text("Invalid Role"),
              content: const Text("Please enter a professional job title."),
              actions: [
                  TextButton(onPressed: () {
                      Navigator.pop(context); 
                      setState(() => _isSessionActive = false); 
                  }, child: const Text("OK"))
              ],
          )
      );
  }

  void _confirmEndInterview() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF2A0808),
        title: const Text("Finish Interview?", style: TextStyle(color: Colors.white)),
        content: const Text("Are you sure you want to end? You will be graded based on your current performance.", style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel", style: TextStyle(color: Colors.pinkAccent))),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _isInterviewFinished = true;
                _aiResponse = "Interview Ended. Tap 'Generate Report' below.";
                _isListening = false;
                _flutterTts.stop(); 
              });
            }, 
            style: ElevatedButton.styleFrom(backgroundColor: Colors.pinkAccent, foregroundColor: Colors.white),
            child: const Text("Finish Now")
          ),
        ],
      ),
    );
  }

  void _showReportCard(Map<String, dynamic> data) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E0A0A),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Colors.pinkAccent)),
          title: Center(child: Text("Interview Report", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white))),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: data['decision'] == "Hire" ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
                  child: Icon(
                    data['decision'] == "Hire" ? Icons.check_circle : Icons.cancel, 
                    color: data['decision'] == "Hire" ? Colors.greenAccent : Colors.redAccent,
                    size: 45
                  ),
                ),
                const SizedBox(height: 15),
                Text("${data['score']}/100", style: GoogleFonts.poppins(fontSize: 45, fontWeight: FontWeight.bold, color: Colors.white)),
                Text(data['decision'], style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 20, color: data['decision'] == "Hire" ? Colors.greenAccent : Colors.redAccent)),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), borderRadius: BorderRadius.circular(10)),
                  child: Text(data['feedback'], style: GoogleFonts.poppins(fontSize: 14, color: Colors.white70), textAlign: TextAlign.center),
                ),
              ],
            ),
          ),
          actions: [
            Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.pinkAccent, foregroundColor: Colors.white),
                child: const Text("Back to Dashboard"),
              ),
            )
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    _speech.stop();
    _flutterTts.stop();
    _rippleController.dispose();
    
    // Dispose videos
    _idleController?.dispose();
    _talkingController?.dispose();
    
    _roleController.dispose();
    super.dispose();
  }

  BoxDecoration _darkMaroonGradient() {
    return const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF1A0505), Color(0xFF2A0808), Color(0xFF3B0B0B)], 
      ),
    );
  }

  // --- NEW WIDGET: VIDEO AVATAR WITH ZOOM & CROP ---
  Widget _buildVideoAvatar() {
    if (!_videosInitialized || _idleController == null || _talkingController == null) {
      return Container(
        width: 180, height: 180,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.black26),
        child: const Center(child: CircularProgressIndicator(color: Colors.pinkAccent)),
      );
    }

    // Determine active video based on TTS state
    VideoPlayerController activeController = _isAiSpeaking ? _talkingController! : _idleController!;

    if (_isAiSpeaking) {
      _idleController!.pause();
      if (!activeController.value.isPlaying) activeController.play();
    } else {
      _talkingController!.pause();
      if (!activeController.value.isPlaying) activeController.play();
    }

    return Container(
      width: 180,
      height: 180,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _isAiSpeaking ? Colors.pinkAccent : Colors.white24, width: 3),
        boxShadow: _isAiSpeaking ? [BoxShadow(color: Colors.pinkAccent.withOpacity(0.5), blurRadius: 20)] : [],
      ),
      child: ClipOval(
        child: Transform.scale(
          scale: 1.35, // THIS ZOOMS PAST THE WHITE EDGES!
          child: FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: activeController.value.size.width,
              height: activeController.value.size.height,
              child: VideoPlayer(activeController),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Container(
        decoration: _darkMaroonGradient(),
        child: SafeArea(
          child: !_isSessionActive ? _buildSelectionScreen() : _buildInterviewScreen(),
        ),
      ),
    );
  }

  Widget _buildSelectionScreen() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(30.0),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.pinkAccent.withOpacity(0.1)),
              child: const Icon(Icons.mic_none_rounded, size: 80, color: Colors.pinkAccent),
            ),
            const SizedBox(height: 20),
            Text("Mock Interview", style: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
            Text("Master your speech before the real deal.", style: GoogleFonts.poppins(color: Colors.white54)),
            const SizedBox(height: 50),
            
            TextField(
              controller: _roleController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: "Target Job Role",
                labelStyle: const TextStyle(color: Colors.white70),
                hintText: "e.g. Java Developer",
                hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Colors.pinkAccent.withOpacity(0.3)), borderRadius: BorderRadius.circular(15)),
                focusedBorder: OutlineInputBorder(borderSide: const BorderSide(color: Colors.pinkAccent), borderRadius: BorderRadius.circular(15)),
                prefixIcon: const Icon(Icons.work_outline, color: Colors.pinkAccent),
                filled: true,
                fillColor: Colors.white.withOpacity(0.05),
              ),
            ),
            const SizedBox(height: 40),

            _modeButton("Technical Round", Icons.code, Colors.pinkAccent, "Technical"),
            const SizedBox(height: 20),
            _modeButton("HR Round", Icons.people_outline, Colors.orangeAccent, "HR"),
          ],
        ),
      ),
    );
  }

  Widget _modeButton(String title, IconData icon, Color color, String type) {
    return GestureDetector(
      onTap: () => _startInterview(type),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.5), width: 1),
          boxShadow: [BoxShadow(color: color.withOpacity(0.1), blurRadius: 10)],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: color.withOpacity(0.2), shape: BoxShape.circle),
              child: Icon(icon, size: 30, color: color),
            ),
            const SizedBox(width: 20),
            Text(title, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white)),
            const Spacer(),
            Icon(Icons.arrow_forward_ios, size: 18, color: color.withOpacity(0.8)),
          ],
        ),
      ),
    );
  }

  Widget _buildInterviewScreen() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)),
                child: Text("Q: $_questionCount/10", style: GoogleFonts.poppins(color: Colors.pinkAccent, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              if (!_isInterviewFinished)
                GestureDetector(
                  onTap: _confirmEndInterview,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                    decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.2), border: Border.all(color: Colors.redAccent), borderRadius: BorderRadius.circular(20)),
                    child: Text("End Now", style: GoogleFonts.poppins(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                  ),
                )
            ],
          ),
        ),

        Expanded(
          flex: 4,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    if (_isAiSpeaking)
                      ScaleTransition(
                        scale: _rippleController,
                        child: Container(
                          width: 210, height: 210,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.pinkAccent.withOpacity(0.1)),
                        ),
                      ),
                    
                    // REPLACED WITH THE VIDEO AVATAR
                    _buildVideoAvatar(),
                  ],
                ),
                const SizedBox(height: 30),
                
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 30),
                    child: Text(
                      _aiResponse,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(fontSize: 19, color: Colors.white, height: 1.5, fontWeight: FontWeight.w400),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(25, 20, 25, 35),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(40), topRight: Radius.circular(40)),
            border: Border.all(color: Colors.white10)
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min, 
            children: [
              if (_userTranscript.isNotEmpty)
                Container(
                  height: 90, width: double.infinity,
                  padding: const EdgeInsets.all(15), margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white24)),
                  child: SingleChildScrollView(
                    reverse: true, 
                    child: Text(_userTranscript, textAlign: TextAlign.center, style: GoogleFonts.poppins(fontSize: 16, color: Colors.white70)),
                  ),
                )
              else if (_isListening)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Text("Listening closely...", style: GoogleFonts.poppins(fontSize: 16, color: Colors.pinkAccent, fontStyle: FontStyle.italic)),
                )
              else if (!_isInterviewFinished)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Text("Interviewer is waiting for your response", style: GoogleFonts.poppins(color: Colors.white54, fontSize: 13)),
                ),

              if (_isInterviewFinished)
                SizedBox(
                  width: double.infinity, height: 60,
                  child: ElevatedButton.icon(
                    onPressed: _isGeneratingReport ? null : _generateReport,
                    icon: const Icon(Icons.analytics),
                    label: Text(_isGeneratingReport ? "GRADING..." : "VIEW FINAL REPORT", style: GoogleFonts.poppins(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.pinkAccent, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                  ),
                )
              else if (_isReviewingAnswer)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _actionButton(Icons.refresh, "Retry", Colors.orangeAccent, () {
                      setState(() { _userTranscript = ""; _isReviewingAnswer = false; });
                    }),
                    _actionButton(Icons.send, "Confirm", Colors.greenAccent, () => _sendToAI(_userTranscript)),
                  ],
                )
              else
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: _listen,
                      child: Container(
                        height: 85, width: 85,
                        decoration: BoxDecoration(
                          color: _isListening ? Colors.pinkAccent : Colors.white10,
                          shape: BoxShape.circle,
                          border: Border.all(color: _isListening ? Colors.pinkAccent : Colors.white30, width: 2),
                          boxShadow: _isListening ? [BoxShadow(color: Colors.pinkAccent.withOpacity(0.5), blurRadius: 25, spreadRadius: 5)] : [],
                        ),
                        child: Icon(_isListening ? Icons.graphic_eq : Icons.mic, color: Colors.white, size: 40),
                      ),
                    ),
                    if (_isListening) ...[
                      const SizedBox(width: 20),
                      GestureDetector(
                        onTap: () {
                          _speech.stop();
                          setState(() {
                            _isListening = false;
                            if (_userTranscript.isNotEmpty) _isReviewingAnswer = true;
                          });
                        },
                        child: Container(
                          height: 50, width: 50,
                          decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                          child: const Icon(Icons.stop, color: Colors.white),
                        ),
                      )
                    ]
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _actionButton(IconData icon, String label, Color color, VoidCallback onTap) {
    return Column(
      children: [
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: 65, width: 65,
            decoration: BoxDecoration(color: color.withOpacity(0.15), shape: BoxShape.circle, border: Border.all(color: color, width: 2)),
            child: Icon(icon, color: color, size: 30),
          ),
        ),
        const SizedBox(height: 10),
        Text(label, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white70))
      ],
    );
  }
}