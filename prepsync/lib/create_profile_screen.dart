// lib/create_profile_screen.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:prepsync/dashboard_screen.dart';
import 'package:prepsync/api_config.dart';

class CreateProfileScreen extends StatefulWidget {
  final int userId;
  final String? initialName;
  const CreateProfileScreen({required this.userId, this.initialName, super.key});

  @override
  State<CreateProfileScreen> createState() => _CreateProfileScreenState();
}

class _CreateProfileScreenState extends State<CreateProfileScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isLoading = false;

  final _page1Key = GlobalKey<FormState>();
  final _page2Key = GlobalKey<FormState>();
  final _page3Key = GlobalKey<FormState>();

  late TextEditingController _nameController;
  final _headlineController = TextEditingController();
  final _universityController = TextEditingController();
  final _cityController = TextEditingController();
  final _skillsController = TextEditingController();
  final _otherQualificationController = TextEditingController();
  final _otherRoleController = TextEditingController();

  String? _selectedQualification;
  String? _selectedGradYear;
  String? _selectedRole;

  // Colors from your new Theme
  final Color primaryNavy = const Color(0xFF0A2540);
  final Color accentCyan = const Color(0xFF00D4FF);
  final Color bgWhite = const Color(0xFFF8F9FC);

  final List<String> _qualifications = [
    'B.Tech / B.E. - Computer Science & Engineering',
    'B.Tech / B.E. - Information Technology',
    'B.Tech / B.E. - Electronics & Telecommunication',
    'MCA (Master of Computer Applications)',
    'BCA (Bachelor of Computer Applications)',
    'BSc - Computer Science',
    'Other'
  ];
  
  final List<String> _gradYears = List<String>.generate(8, (i) => (DateTime.now().year - 2 + i).toString());

  final List<String> _roles = [
    'Software Development Engineer (SDE)',
    'Frontend Developer',
    'Backend Developer',
    'Full-Stack Developer',
    'Data Analyst',
    'QA / Test Engineer',
    'DevOps Engineer',
    'Other'
  ];

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  Future<void> _submitProfile() async {
    if (!(_page3Key.currentState?.validate() ?? false)) {
      _showSnackBar('Please fill all required fields on this page.', isError: true);
      return;
    }
    
    setState(() => _isLoading = true);

    final url = '$baseUrl/create-profile';
    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'user_id': widget.userId,
          'name': _nameController.text,
          'headline': _headlineController.text,
          'education': _selectedQualification == 'Other' ? _otherQualificationController.text : _selectedQualification,
          'university': _universityController.text,
          'graduation_year': _selectedGradYear,
          'city': _cityController.text,
          'role_preference': _selectedRole == 'Other' ? _otherRoleController.text : _selectedRole,
          'skills': _skillsController.text,
        }),
      );

      if (!mounted) return;
      if (response.statusCode == 201) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => DashboardScreen(userId: widget.userId)),
        );
      } else {
        final responseData = json.decode(response.body);
        _showSnackBar(responseData['message'] ?? 'An error occurred.', isError: true);
      }
    } catch (e) {
      _showSnackBar('Could not connect to the server.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
  
  void _showSnackBar(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _nextPage() {
    GlobalKey<FormState> currentKey;
    if (_currentPage == 0) currentKey = _page1Key;
    else currentKey = _page2Key;

    if (!(currentKey.currentState?.validate() ?? false)) return;

    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _previousPage() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgWhite,
      appBar: AppBar(
        title: Text('Setup Profile (${_currentPage + 1}/3)', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        backgroundColor: primaryNavy,
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: Column(
        children: [
          // Progress Bar
          TweenAnimationBuilder<double>(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            tween: Tween<double>(begin: _currentPage / 3.0, end: (_currentPage + 1) / 3.0),
            builder: (context, value, _) => LinearProgressIndicator(
              value: value,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(accentCyan),
              minHeight: 6,
            ),
          ),
          
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: (page) => setState(() => _currentPage = page),
              physics: const NeverScrollableScrollPhysics(),
              children: [
                _buildPage(key: _page1Key, title: 'Personal Details', subtitle: "Let's get to know you", children: _buildPageOne()),
                _buildPage(key: _page2Key, title: 'Education', subtitle: "Your academic journey", children: _buildPageTwo()),
                _buildPage(key: _page3Key, title: 'Career Goals', subtitle: "What are you aiming for?", children: _buildPageThree()),
              ],
            ),
          ),
          
          // Bottom Navigation Buttons
          Container(
            padding: const EdgeInsets.all(20.0),
            color: Colors.white,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (_currentPage > 0)
                  TextButton.icon(
                    onPressed: _previousPage, 
                    icon: const Icon(Icons.arrow_back), 
                    label: Text('Back', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                    style: TextButton.styleFrom(foregroundColor: Colors.grey),
                  )
                else
                  const SizedBox(width: 80), // Spacer

                if (_isLoading)
                  CircularProgressIndicator(color: accentCyan)
                else
                  ElevatedButton.icon(
                    onPressed: _currentPage == 2 ? _submitProfile : _nextPage,
                    icon: Icon(_currentPage == 2 ? Icons.check_circle : Icons.arrow_forward),
                    label: Text(_currentPage == 2 ? 'Finish Setup' : 'Next'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryNavy,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage({required GlobalKey<FormState> key, required String title, required String subtitle, required List<Widget> children}) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Form(
        key: key, 
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, 
          children: [
            Text(title, style: GoogleFonts.poppins(fontSize: 28, fontWeight: FontWeight.bold, color: primaryNavy)),
            Text(subtitle, style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey)),
            const SizedBox(height: 30),
            ...children
          ]
        )
      ),
    );
  }

  // --- FORM FIELDS STYLING ---
  InputDecoration _inputDeco(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade200)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: accentCyan, width: 1.5)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }

  List<Widget> _buildPageOne() {
    return [
      TextFormField(
        controller: _nameController,
        decoration: _inputDeco('Full Name'),
        validator: (value) => (value == null || value.isEmpty) ? 'Please enter your name' : null,
      ),
      const SizedBox(height: 20),
      TextFormField(
        controller: _headlineController,
        decoration: _inputDeco('Profile Headline', hint: 'e.g., Aspiring Software Engineer'),
        validator: (value) => (value == null || value.isEmpty) ? 'Please enter a headline' : null,
      ),
    ];
  }

  List<Widget> _buildPageTwo() {
    return [
      DropdownButtonFormField<String>(
        value: _selectedQualification,
        decoration: _inputDeco('Highest Qualification'),
        items: _qualifications.map((String value) {
          return DropdownMenuItem<String>(value: value, child: Text(value, overflow: TextOverflow.ellipsis));
        }).toList(),
        onChanged: (newValue) => setState(() => _selectedQualification = newValue),
        validator: (value) => value == null ? 'Please select a qualification' : null,
        isExpanded: true,
      ),
      if (_selectedQualification == 'Other') ...[
        const SizedBox(height: 20),
        TextFormField(
          controller: _otherQualificationController,
          decoration: _inputDeco('Specify Qualification'),
          validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
        ),
      ],
      const SizedBox(height: 20),
      TextFormField(
        controller: _universityController,
        decoration: _inputDeco('College/University Name'),
        validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
      ),
      const SizedBox(height: 20),
      DropdownButtonFormField<String>(
        value: _selectedGradYear,
        decoration: _inputDeco('Graduation Year'),
        items: _gradYears.map((String value) {
          return DropdownMenuItem<String>(value: value, child: Text(value));
        }).toList(),
        onChanged: (newValue) => setState(() => _selectedGradYear = newValue),
        validator: (value) => value == null ? 'Required' : null,
      ),
      const SizedBox(height: 20),
      TextFormField(
        controller: _cityController,
        decoration: _inputDeco('City'),
        validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
      ),
    ];
  }

  List<Widget> _buildPageThree() {
    return [
      DropdownButtonFormField<String>(
        value: _selectedRole,
        decoration: _inputDeco('Target Role'),
        items: _roles.map((String value) {
          return DropdownMenuItem<String>(value: value, child: Text(value, overflow: TextOverflow.ellipsis));
        }).toList(),
        onChanged: (newValue) => setState(() => _selectedRole = newValue),
        validator: (value) => value == null ? 'Please select a role' : null,
        isExpanded: true,
      ),
      if (_selectedRole == 'Other') ...[
        const SizedBox(height: 20),
        TextFormField(
          controller: _otherRoleController,
          decoration: _inputDeco('Specify Role'),
          validator: (value) => (value == null || value.isEmpty) ? 'Required' : null,
        ),
      ],
      const SizedBox(height: 20),
      TextFormField(
        controller: _skillsController,
        decoration: _inputDeco('Key Skills', hint: 'Comma-separated, e.g., Python, Flutter'),
        maxLines: 3,
        validator: (value) => (value == null || value.isEmpty) ? 'Please list your skills' : null,
      ),
    ];
  }
}