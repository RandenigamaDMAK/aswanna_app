import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'farmer_dashboard.dart';
import 'buyer_dashboard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _verificationId;
  bool _isOtpSent = false;
  bool _isLoading = false;
  String _selectedRole = 'Farmer';
  bool _isSigningIn = false;

  void _sendOTP() async {
    String phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      _showSnackBar('කරුණාකර දුරකථන අංකය ඇතුළත් කරන්න.');
      return;
    }

    setState(() => _isLoading = true);

    await _auth.verifyPhoneNumber(
      phoneNumber: phone,
      verificationCompleted: (PhoneAuthCredential credential) async {
        await _auth.signInWithCredential(credential);
        _checkUserRoleAndNavigate();
      },
      verificationFailed: (FirebaseAuthException e) {
        setState(() => _isLoading = false);
        _showSnackBar('ගැටලුවක් පවතී: ${e.message}');
      },
      codeSent: (String verificationId, int? resendToken) {
        setState(() {
          _isLoading = false;
          _isOtpSent = true;
          _verificationId = verificationId;
        });
        _showSnackBar('OTP කේතය සාර්ථකව ඔබගේ දුරකථනයට එවන ලදී.');
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        _verificationId = verificationId;
      },
    );
  }

  void _verifyOTP() async {
    String otp = _otpController.text.trim();
    if (otp.isEmpty || _verificationId == null) {
      _showSnackBar('කරුණාකර ලැබුණු OTP කේතය ඇතුළත් කරන්න.');
      return;
    }

    setState(() => _isLoading = true);

    try {
      AuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );

      await _auth.signInWithCredential(credential);
      _checkUserRoleAndNavigate();
    } catch (e) {
      setState(() => _isLoading = false);
      _showSnackBar('ඇතුළත් කළ OTP කේතය වැරදියි.');
    }
  }

  void _checkUserRoleAndNavigate() async {
    User? user = _auth.currentUser;
    if (user == null) return;

    try {
      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(user.uid).get();

      if (userDoc.exists) {
        String role = userDoc.get('role');
        _navigateToDashboard(role);
      } else {
        if (_isSigningIn) {
          _showSnackBar('මෙම අංකයෙන් ගිණුමක් හමු නොවීය. කරුණාකර ලියාපදිංචි වන්න.');
          await _auth.signOut();
          setState(() {
            _isSigningIn = false;
            _isOtpSent = false;
          });
        } else {
          await _firestore.collection('users').doc(user.uid).set({
            'uid': user.uid,
            'phone': user.phoneNumber,
            'role': _selectedRole,
            'createdAt': FieldValue.serverTimestamp(),
          });
          _navigateToDashboard(_selectedRole);
        }
      }
    } catch (e) {
      _showSnackBar('දත්ත පරීක්ෂා කිරීමේදී දෝෂයක් සිදු විය.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _navigateToDashboard(String role) {
    Widget targetDashboard = (role == 'Farmer')
        ? const FarmerDashboard()
        : const BuyerDashboard();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => targetDashboard),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF2E7D32)))
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.eco,
                          size: 70,
                          color: Color(0xFF2E7D32),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'අස්වන්න',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2E7D32),
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'ශ්‍රී ලාංකීය ගොවි-වෙළඳ ජාලය',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14, 
                          color: Colors.grey,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 40),

                      if (!_isOtpSent && !_isSigningIn) ...[
                        const Text(
                          'ඔබ ඇතුළු වන්නේ කවුරුන් ලෙසද?',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildRoleCard(
                                role: 'Farmer',
                                title: 'ගොවි',
                                icon: Icons.agriculture,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildRoleCard(
                                role: 'Buyer',
                                title: 'වෙළෙන්දා',
                                icon: Icons.local_mall,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                      ],

                      if (!_isOtpSent && _isSigningIn) ...[
                        const Text(
                          'දැනටමත් ගිණුමක් පවතී (Sign In)',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF2E7D32)),
                        ),
                        const SizedBox(height: 16),
                      ],

                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: _phoneController,
                          enabled: !_isOtpSent,
                          keyboardType: TextInputType.phone,
                          style: const TextStyle(fontSize: 15),
                          decoration: InputDecoration(
                            labelText: 'දුරකථන අංකය (උදා: +94771234567)',
                            labelStyle: const TextStyle(fontSize: 13, color: Colors.grey),
                            prefixIcon: const Icon(Icons.phone, color: Color(0xFF2E7D32), size: 20),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (_isOtpSent) ...[
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.02),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontSize: 15, letterSpacing: 2),
                            decoration: InputDecoration(
                              labelText: 'OTP කේතය ඇතුළත් කරන්න',
                              labelStyle: const TextStyle(fontSize: 13, color: Colors.grey),
                              prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF2E7D32), size: 20),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(vertical: 16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],

                      SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2E7D32),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: _isOtpSent ? _verifyOTP : _sendOTP,
                          child: Text(
                            _isOtpSent
                                ? (_isSigningIn ? 'ඇතුළු වන්න' : 'ලියාපදිංචි වන්න')
                                : 'OTP කේතය ලබාගන්න',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (!_isOtpSent)
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _isSigningIn = !_isSigningIn;
                            });
                          },
                          child: Text(
                            _isSigningIn
                                ? 'නව ගිණුමක් සෑදීමට අවශ්‍යද? Register'
                                : 'දැනටමත් ගිණුමක් තිබේද? Sign In',
                            style: const TextStyle(color: Color(0xFF2E7D32), fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildRoleCard({required String role, required String title, required IconData icon}) {
    bool isSelected = _selectedRole == role;
    return GestureDetector(
      onTap: () => setState(() => _selectedRole = role),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE8F5E9) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? const Color(0xFF2E7D32) : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 32,
              color: isSelected ? const Color(0xFF2E7D32) : Colors.grey,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? const Color(0xFF2E7D32) : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}