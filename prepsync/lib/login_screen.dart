import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:prepsync/create_profile_screen.dart';
import 'package:prepsync/dashboard_screen.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:simple_animations/simple_animations.dart';
import 'package:prepsync/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart'; // NEW IMPORT

enum AuthMode { signup, login }

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  AuthMode _authMode = AuthMode.login;
  bool _isLoading = false;
  bool _isPasswordVisible = false;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _forgotPasswordController = TextEditingController();
  
  // --- NEW: SAVE SESSION LOGIC ---
  Future<void> _navigateOnSuccess(int userId, bool profileExists, {String? name}) async {
    // 1. Save User ID to Phone Storage
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('userId', userId);
    
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => profileExists
            ? DashboardScreen(userId: userId)
            : CreateProfileScreen(userId: userId, initialName: name),
      ),
    );
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _formKey.currentState?.save();
    setState(() => _isLoading = true);
    
    String endpoint = _authMode == AuthMode.login ? '/login' : '/register';
    final url = '$baseUrl$endpoint';

    try {
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': _emailController.text.trim(), // Added trim() to prevent space errors
          'password': _passwordController.text,
        }),
      );
      
      final responseData = json.decode(response.body);
      
      if (!mounted) return;

      if (response.statusCode >= 400) {
        _showSnackBar(responseData['message'], isError: true);
      } else {
        if (_authMode == AuthMode.login) {
          await _navigateOnSuccess(responseData['user_id'], responseData['profile_exists']);
        } else {
          _showSnackBar('Registration successful! Please log in.', isError: false);
          _switchAuthMode();
        }
      }
    } catch (e) {
      _showSnackBar('Connection Error: Is backend running?', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      // FORCE ACCOUNT SELECTION FIX:
      // Ensures the user can choose an account every time they click the button
      final GoogleSignIn googleSignIn = GoogleSignIn();
      await googleSignIn.signOut(); 
      
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }
      
      const url = '$baseUrl/google-auth'; 
      final response = await http.post(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({'email': googleUser.email}),
      );
      
      final responseData = json.decode(response.body);
      if (!mounted) return;

      if (response.statusCode == 200) {
        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final AuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        await FirebaseAuth.instance.signInWithCredential(credential);
        
        await _navigateOnSuccess(
          responseData['user_id'], 
          responseData['profile_exists'],
          name: googleUser.displayName,
        );
      } else {
         _showSnackBar(responseData['message'], isError: true);
      }
    } catch (e) {
      _showSnackBar('Google Sign-In failed. Try again.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _forgotPassword() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Password'),
        content: TextField(
          controller: _forgotPasswordController,
          decoration: const InputDecoration(labelText: 'Enter your email'),
        ),
        actions: <Widget>[
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          ElevatedButton(
            child: const Text('Submit'),
            onPressed: () async {
              final dialogContext = ctx;
              try {
                await http.post(
                  Uri.parse('$baseUrl/forgot-password'),
                  headers: {'Content-Type': 'application/json'},
                  body: json.encode({'email': _forgotPasswordController.text.trim()}),
                );
                if (!mounted) return;
                Navigator.of(dialogContext).pop();
                _showSnackBar('Reset link sent (if account exists).', isError: false);
              } catch (e) {
                print(e);
              }
            },
          )
        ],
      ),
    );
  }

  void _switchAuthMode() {
    setState(() {
      _authMode = _authMode == AuthMode.login ? AuthMode.signup : AuthMode.login;
    });
  }

  void _showSnackBar(String message, {required bool isError}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.green,
      ),
    );
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Gradient Background matched to new theme
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0A2540), Color(0xFF1E3A5F)], // Professional Navy Gradient
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: PlayAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 800),
                builder: (context, value, child) {
                  return Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, 50 * (1 - value)),
                      child: child,
                    ),
                  );
                },
                child: Column(
                  children: [
                    const SizedBox(height: 20),
                    const Icon(Icons.psychology, color: Colors.white, size: 70),
                    const SizedBox(height: 10),
                    Text(
                      'PrepSync',
                      style: GoogleFonts.poppins(fontSize: 36, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    Text(
                      'Unlock Your Future.',
                      style: GoogleFonts.poppins(fontSize: 16, color: Colors.white70),
                    ),
                    const SizedBox(height: 40),
                    
                    // LOGIN CARD
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 15, offset: const Offset(0, 5))
                        ],
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _authMode == AuthMode.login ? "Welcome Back" : "Create Account",
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: const Color(0xFF0A2540)),
                            ),
                            const SizedBox(height: 25),
                            
                            TextFormField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress, // Shows @ on keyboard
                              decoration: _buildInputDecoration(hint: 'Email', icon: Icons.email_outlined),
                              validator: (value) {
                                if (value == null || value.isEmpty) {
                                  return 'Please enter an email';
                                }
                                // STRICT REGEX EMAIL VALIDATION
                                bool isValid = RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$").hasMatch(value.trim());
                                if (!isValid) {
                                  return 'Please enter a valid email address';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 15),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: !_isPasswordVisible,
                              decoration: _buildInputDecoration(
                                hint: 'Password',
                                icon: Icons.lock_outline,
                              ).copyWith(
                                suffixIcon: IconButton(
                                  icon: Icon(_isPasswordVisible ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                                  onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
                                ),
                              ),
                              validator: (value) => (value == null || value.length < 4) ? 'Min 4 chars required' : null,
                            ),
                            
                            if (_authMode == AuthMode.signup) ...[
                              const SizedBox(height: 15),
                              TextFormField(
                                obscureText: true,
                                decoration: _buildInputDecoration(hint: 'Confirm Password', icon: Icons.lock_outline),
                                validator: (value) => (value != _passwordController.text) ? 'Passwords do not match' : null,
                              ),
                            ],

                            if (_authMode == AuthMode.login)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _forgotPassword,
                                  child: const Text('Forgot Password?', style: TextStyle(color: Colors.grey)),
                                ),
                              ),
                            
                            const SizedBox(height: 20),
                            
                            if (_isLoading)
                              const Center(child: CircularProgressIndicator(color: Color(0xFF0A2540)))
                            else
                              ElevatedButton(
                                onPressed: _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF00D4FF), // Secondary Cyan
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 15),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: Text(
                                  _authMode == AuthMode.login ? 'LOGIN' : 'SIGN UP',
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                              ),
                            
                            const SizedBox(height: 15),
                            TextButton(
                              onPressed: _switchAuthMode,
                              child: Text(
                                _authMode == AuthMode.login ? 'New here? Create Account' : 'Have an account? Login',
                                style: const TextStyle(color: Color(0xFF0A2540), fontWeight: FontWeight.w600),
                              ),
                            ),
                            
                            const Divider(height: 30),
                            
                            OutlinedButton.icon(
                              icon: const FaIcon(FontAwesomeIcons.google, color: Colors.red),
                              label: const Text('Sign in with Google', style: TextStyle(color: Colors.black87)),
                              onPressed: _signInWithGoogle,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 15),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _buildInputDecoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: Colors.grey),
      filled: true,
      fillColor: Colors.grey.shade100,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
    );
  }
}