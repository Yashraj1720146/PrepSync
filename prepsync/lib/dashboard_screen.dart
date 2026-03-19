import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';

// SCREEN IMPORTS
import 'package:prepsync/api_config.dart';
import 'package:prepsync/login_screen.dart';
import 'package:prepsync/chat_screen.dart';
import 'package:prepsync/resume_analyzer_screen.dart';
import 'package:prepsync/interview_screen.dart';
import 'package:prepsync/workplace_communication_screen.dart';
import 'package:prepsync/aptitude_screen.dart';
import 'package:prepsync/profile_screen.dart';
import 'package:prepsync/settings_screen.dart';

class DashboardScreen extends StatefulWidget {
  final int userId;
  const DashboardScreen({required this.userId, super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _userName = 'User';
  Map<String, double> _scores = {
    "Resume": 0,
    "Aptitude": 0,
    "Interview": 0,
    "Communication": 0
  };
  
  Map<String, int> _activityData = {};
  int _currentStreak = 0;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchDashboardData();
  }

  Future<void> _fetchDashboardData() async {
    try {
      final responses = await Future.wait([
        http.get(Uri.parse('$baseUrl/profile/${widget.userId}')),
        http.get(Uri.parse('$baseUrl/performance/${widget.userId}')),
        http.get(Uri.parse('$baseUrl/activity-history/${widget.userId}')),
      ]);

      if (!mounted) return;

      if (responses[0].statusCode == 200) {
        setState(() => _userName = json.decode(responses[0].body)['name']);
      }

      if (responses[1].statusCode == 200) {
        final perfData = json.decode(responses[1].body);
        setState(() {
          _scores = {
            "Resume": (perfData['resume_score'] as num).toDouble(),
            "Aptitude": (perfData['aptitude_avg'] as num).toDouble(),
            "Interview": (perfData['interview_avg'] as num).toDouble(),
            "Communication": (perfData['communication_avg'] as num).toDouble(),
          };
        });
      }

      if (responses[2].statusCode == 200) {
        final List history = json.decode(responses[2].body);
        Map<String, int> tempActivity = {};
        for (var entry in history) {
          String date = entry['date']; 
          tempActivity[date] = (tempActivity[date] ?? 0) + 1;
        }
        setState(() {
          _activityData = tempActivity;
          _calculateStreak();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _calculateStreak() {
    int streak = 0;
    DateTime today = DateTime.now();
    for (int i = 0; i < 30; i++) {
      String dateStr = DateFormat('yyyy-MM-dd').format(today.subtract(Duration(days: i)));
      if (_activityData.containsKey(dateStr)) {
        streak++;
      } else if (i > 0) {
        break; 
      }
    }
    _currentStreak = streak;
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await GoogleSignIn().signOut();
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()), 
        (route) => false
      );
    }
  }

  double get _overallReadiness => _scores.values.reduce((a, b) => a + b) / 4;

  String _getSmartRecommendation() {
    if (_scores.values.every((score) => score == 0)) {
      return "You haven't started your preparation yet! Tap on any training module below to take your first test and generate your AI baseline.";
    }
    
    if (_scores.values.every((score) => score >= 80)) {
      return "Incredible performance! Your scores are highly competitive for top-tier companies. Keep practicing daily to maintain your streak!";
    }

    String lowestModule = "Resume";
    double lowestScore = _scores["Resume"]!;

    _scores.forEach((key, value) {
      if (value < lowestScore) {
        lowestScore = value;
        lowestModule = key;
      }
    });

    switch (lowestModule) {
      case "Resume":
        return "PrepSync AI noticed your Resume ATS score is your weakest point. Upload your latest CV to see what critical keywords you're missing!";
      case "Aptitude":
        return "Your Logical Aptitude score needs a boost. Take a quick 5-minute technical quiz to sharpen your problem-solving skills.";
      case "Interview":
        return "You're doing great, but your Mock Interview score is lagging. Practice a quick HR round today to build your speaking confidence!";
      case "Communication":
        return "Workplace Communication is currently your lowest score. Try the Comm. Lab to practice writing professional emails and chats.";
      default:
        return "Keep practicing across all modules to increase your overall readiness score!";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout_rounded, color: Colors.white))
        ],
      ),
      drawer: _buildDrawer(),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)], 
          ),
        ),
        // --- UPDATED LOADING SCREEN HERE ---
        child: _isLoading
            ? _buildLoadingScreen()
            : Stack(
                children: [
                  RefreshIndicator(
                    onRefresh: _fetchDashboardData,
                    color: Colors.cyanAccent,
                    backgroundColor: const Color(0xFF0F2027),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 110, 20, 40),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "Hello, $_userName", 
                                      style: GoogleFonts.poppins(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
                                      maxLines: 1, 
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    Text("Track your progress today.", style: GoogleFonts.poppins(fontSize: 16, color: Colors.white70)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 15), 
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(15)),
                                child: Column(
                                  children: [
                                    const Icon(Icons.local_fire_department, color: Colors.orange, size: 28),
                                    Text("$_currentStreak", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              )
                            ],
                          ),
                          const SizedBox(height: 35),
                          
                          _buildReadinessCard(),
                          const SizedBox(height: 30),

                          Text("Consistency Tracker", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                          const SizedBox(height: 15),
                          _buildActivityHeatmap(),
                          
                          const SizedBox(height: 35),
                          Text("Performance Radar", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                          const SizedBox(height: 15),
                          _buildRadarChart(),
                          
                          const SizedBox(height: 40),
                          Text("AI Smart Recommendation", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                          const SizedBox(height: 15),
                          _buildSmartRecommendationCard(),

                          const SizedBox(height: 40),
                          Text("Training Modules", style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                          const SizedBox(height: 15),
                          _buildModuleGrid(),
                          
                          const SizedBox(height: 80),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 25, right: 25,
                    child: FloatingActionButton.large(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatScreen())),
                      backgroundColor: Colors.cyanAccent,
                      elevation: 12,
                      child: const Icon(Icons.smart_toy_rounded, color: Colors.black, size: 40),
                    ),
                  )
                ],
              ),
      ),
    );
  }

  // --- NEW WIDGET: CLOUD LOADING SCREEN ---
  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(color: Colors.cyanAccent, strokeWidth: 3),
          const SizedBox(height: 40),
          const Icon(Icons.cloud_sync_rounded, color: Colors.cyanAccent, size: 50),
          const SizedBox(height: 15),
          Text(
            "Waking up AI Servers...",
            style: GoogleFonts.poppins(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              "To keep PrepSync free, our cloud servers sleep when inactive. The first load might take up to 50 seconds. Hang tight!",
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.white54, fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmartRecommendationCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4A00E0), Color(0xFF8E2DE2)], 
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [BoxShadow(color: Colors.purpleAccent.withOpacity(0.4), blurRadius: 15, offset: const Offset(0, 5))],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.auto_awesome, color: Colors.yellowAccent, size: 28),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("PrepSync AI Insights", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                Text(
                  _getSmartRecommendation(), 
                  style: GoogleFonts.poppins(color: Colors.white.withOpacity(0.9), fontSize: 13, height: 1.4),
                ),
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildActivityHeatmap() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Last 12 Weeks", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 12)),
              Row(
                children: [
                  const Text("Less ", style: TextStyle(color: Colors.white38, fontSize: 10)),
                  _colorBox(Colors.white10),
                  const SizedBox(width: 4),
                  _colorBox(Colors.cyan.withOpacity(0.3)),
                  const SizedBox(width: 4),
                  _colorBox(Colors.cyanAccent),
                  const Text(" More", style: TextStyle(color: Colors.white38, fontSize: 10)),
                ],
              )
            ],
          ),
          const SizedBox(height: 15),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(12, (weekIndex) {
                return Column(
                  children: List.generate(7, (dayIndex) {
                    DateTime date = DateTime.now().subtract(Duration(days: (11 - weekIndex) * 7 + (6 - dayIndex)));
                    String dateKey = DateFormat('yyyy-MM-dd').format(date);
                    
                    String displayDate = DateFormat('MMM dd').format(date); 
                    bool isToday = dateKey == DateFormat('yyyy-MM-dd').format(DateTime.now());
                    int intensity = _activityData[dateKey] ?? 0;

                    String tooltipText = intensity == 0 
                        ? "$displayDate: No Activity" 
                        : (intensity == 1 ? "$displayDate: 1 Activity" : "$displayDate: $intensity Activities");
                    if (isToday) tooltipText = "Today ($displayDate)";
                    
                    return Tooltip(
                      message: tooltipText,
                      triggerMode: TooltipTriggerMode.tap, 
                      preferBelow: false,
                      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8)),
                      textStyle: const TextStyle(color: Colors.white, fontSize: 12),
                      child: Container(
                        width: 14,
                        height: 14,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: intensity == 0 
                              ? Colors.white10 
                              : (intensity == 1 ? Colors.cyan.withOpacity(0.5) : Colors.cyanAccent),
                          borderRadius: BorderRadius.circular(3),
                          border: isToday ? Border.all(color: Colors.white, width: 1.5) : null,
                        ),
                      ),
                    );
                  }),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _colorBox(Color color) => Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)));

  Widget _buildReadinessCard() {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white24, width: 1.5),
        boxShadow: [BoxShadow(color: Colors.black45, blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Current Readiness", style: GoogleFonts.poppins(color: Colors.white70, fontSize: 14)),
              Text("${_overallReadiness.toInt()}%", style: GoogleFonts.poppins(color: Colors.cyanAccent, fontSize: 56, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: Colors.cyanAccent.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
                child: Text("ACTIVE PREP", style: GoogleFonts.poppins(color: Colors.cyanAccent, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
              )
            ],
          ),
          CircularPercentIndicator(
            radius: 55.0, lineWidth: 12.0, animation: true, percent: (_overallReadiness / 100).clamp(0.0, 1.0),
            center: const Icon(Icons.rocket_launch_rounded, color: Colors.cyanAccent, size: 45),
            circularStrokeCap: CircularStrokeCap.round, backgroundColor: Colors.white10, progressColor: Colors.cyanAccent,
          ),
        ],
      ),
    );
  }

  Widget _buildRadarChart() {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), borderRadius: BorderRadius.circular(25), border: Border.all(color: Colors.white10)),
      child: RadarChart(
        RadarChartData(
          dataSets: [
            RadarDataSet(
              fillColor: Colors.cyanAccent.withOpacity(0.25),
              borderColor: Colors.cyanAccent,
              entryRadius: 4,
              dataEntries: [
                RadarEntry(value: _scores['Resume'] ?? 0),
                RadarEntry(value: _scores['Aptitude'] ?? 0),
                RadarEntry(value: _scores['Interview'] ?? 0),
                RadarEntry(value: _scores['Communication'] ?? 0),
              ],
            )
          ],
          radarBackgroundColor: Colors.transparent,
          borderData: FlBorderData(show: false),
          radarBorderData: const BorderSide(color: Colors.transparent),
          titlePositionPercentageOffset: 0.15,
          titleTextStyle: GoogleFonts.poppins(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500),
          getTitle: (index, angle) {
            switch (index) {
              case 0: return const RadarChartTitle(text: 'Resume');
              case 1: return const RadarChartTitle(text: 'Logic');
              case 2: return const RadarChartTitle(text: 'Speaking');
              case 3: return const RadarChartTitle(text: 'Workplace');
              default: return const RadarChartTitle(text: '');
            }
          },
          tickCount: 1, ticksTextStyle: const TextStyle(color: Colors.transparent), gridBorderData: const BorderSide(color: Colors.white12, width: 2),
        ),
      ),
    );
  }

  Widget _buildModuleGrid() {
    return GridView.count(
      shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2, crossAxisSpacing: 20, mainAxisSpacing: 20, childAspectRatio: 1.05,
      children: [
        _moduleCard("Resume ATS", Icons.description_rounded, _scores['Resume']!.toInt(), [const Color(0xFF6A11CB), const Color(0xFF2575FC)], () => _navigate(ResumeAnalyzerScreen(userId: widget.userId))),
        _moduleCard("Aptitude AI", Icons.psychology_rounded, _scores['Aptitude']!.toInt(), [const Color(0xFFFA709A), const Color(0xFFFEE140)], () => _navigate(AptitudeScreen(userId: widget.userId))),
        _moduleCard("Interview Pro", Icons.mic_rounded, _scores['Interview']!.toInt(), [const Color(0xFFFF0844), const Color(0xFFFFB199)], () => _navigate(InterviewScreen(userId: widget.userId))),
        _moduleCard("Comm. Lab", Icons.people_alt_rounded, _scores['Communication']!.toInt(), [const Color(0xFF0BA360), const Color(0xFF3CBA92)], () => _navigate(WorkplaceCommunicationScreen(userId: widget.userId))),
      ],
    );
  }

  Widget _moduleCard(String title, IconData icon, int score, List<Color> colors, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(25),
          boxShadow: [BoxShadow(color: colors[0].withOpacity(0.5), blurRadius: 15, offset: const Offset(0, 8))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Icon(icon, color: Colors.white, size: 32),
              Text("$score%", style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18))
            ]),
            Text(title, style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
          ],
        ),
      ),
    );
  }

  Future<void> _navigate(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
    _fetchDashboardData(); 
  }

  Drawer _buildDrawer() {
    return Drawer(
      backgroundColor: const Color(0xFF0F2027),
      child: Column(
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(color: Color(0xFF0F2027), border: Border(bottom: BorderSide(color: Colors.white10))),
            child: Container(
              alignment: Alignment.bottomLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, 
                children: [
                  const CircleAvatar(radius: 35, backgroundColor: Colors.cyanAccent, child: Icon(Icons.person_rounded, color: Colors.black, size: 40)),
                  const SizedBox(height: 15),
                  Text(_userName, style: GoogleFonts.poppins(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          
          _drawerItem(Icons.person_outline_rounded, 'My Profile', () async {
             Navigator.pop(context); 
             await Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: widget.userId)));
             _fetchDashboardData(); 
          }),
          
          _drawerItem(Icons.settings_outlined, 'Settings', () async {
             Navigator.pop(context); 
             await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
             _fetchDashboardData();
          }),
          const Spacer(),
          const Divider(color: Colors.white12, indent: 20, endIndent: 20),
          _drawerItem(Icons.logout_rounded, 'Logout', _logout, isDestructive: true),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _drawerItem(IconData icon, String title, VoidCallback onTap, {bool isDestructive = false}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 25),
      leading: Icon(icon, color: isDestructive ? Colors.redAccent : Colors.white70),
      title: Text(title, style: GoogleFonts.poppins(color: isDestructive ? Colors.redAccent : Colors.white, fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}