import 'package:flutter/material.dart';

import 'services/api_service.dart';
import 'services/auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  final AuthService _authService = AuthService();

  bool isPasswordVisible = false;
  bool isLoading = false;

  static const Color primaryGreen = Color(0xFF0C927C);
  static const Color textColor = Color(0xFF667085);
  static const Color borderColor = Color(0xFFB8A8A5);

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // =====================================
  // PROSES LOGIN
  // =====================================
  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text;

    if (isLoading) return;

    if (email.isEmpty || password.isEmpty) {
      showMessage('Email dan password wajib diisi.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      isLoading = true;
    });

    try {
      // Login melalui Auth Service
      await _authService.login(email: email, password: password);

      if (!mounted) return;

      // Masuk ke halaman utama
      Navigator.pushNamedAndRemoveUntil(context, '/main', (route) => false);
    } on ApiException catch (error) {
      showMessage(error.message);
    } catch (_) {
      showMessage('Terjadi kesalahan saat login. Silakan coba lagi.');
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // =====================================
  // MENAMPILKAN PESAN
  // =====================================
  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // =====================================
  // TAMPILAN LOGIN
  // =====================================
  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F6F7),
      body: SafeArea(
        child: SingleChildScrollView(
          child: SizedBox(
            height: screenHeight - MediaQuery.of(context).padding.top,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  SizedBox(height: screenHeight * 0.08),

                  // LOGO PILARCARE
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 38,
                        height: 38,
                        child: CustomPaint(
                          painter: LoginPlusLogoPainter(color: primaryGreen),
                        ),
                      ),

                      const SizedBox(width: 12),

                      const Text(
                        'PilarCare',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.bold,
                          color: primaryGreen,
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: screenHeight * 0.12),

                  // FORM LOGIN
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        top: -6,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 15,
                          decoration: const BoxDecoration(
                            color: primaryGreen,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(8),
                            ),
                          ),
                        ),
                      ),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(20, 40, 20, 45),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 15,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Masuk untuk membuka inbox percakapan',
                              style: TextStyle(fontSize: 14, color: textColor),
                            ),

                            const SizedBox(height: 28),

                            // EMAIL
                            const Text(
                              'E-mail',
                              style: TextStyle(fontSize: 13, color: textColor),
                            ),

                            const SizedBox(height: 10),

                            _buildTextField(
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                            ),

                            const SizedBox(height: 20),

                            // PASSWORD
                            const Text(
                              'Password',
                              style: TextStyle(fontSize: 13, color: textColor),
                            ),

                            const SizedBox(height: 10),

                            _buildTextField(
                              controller: passwordController,
                              obscureText: !isPasswordVisible,
                              suffixIcon: IconButton(
                                icon: Icon(
                                  isPasswordVisible
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                  size: 18,
                                  color: textColor,
                                ),
                                onPressed: () {
                                  setState(() {
                                    isPasswordVisible = !isPasswordVisible;
                                  });
                                },
                              ),
                            ),

                            const SizedBox(height: 27),

                            // TOMBOL LOGIN
                            SizedBox(
                              width: double.infinity,
                              height: 42,
                              child: ElevatedButton(
                                onPressed: isLoading ? null : login,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: primaryGreen,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: primaryGreen,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                ),
                                child: isLoading
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Text(
                                        'Masuk',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      Positioned(
                        bottom: -6,
                        left: 25,
                        right: 25,
                        child: Container(
                          height: 6,
                          decoration: const BoxDecoration(
                            color: primaryGreen,
                            borderRadius: BorderRadius.vertical(
                              bottom: Radius.circular(5),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // =====================================
  // TEXT FIELD
  // =====================================
  Widget _buildTextField({
    required TextEditingController controller,
    TextInputType keyboardType = TextInputType.text,
    bool obscureText = false,
    Widget? suffixIcon,
  }) {
    return SizedBox(
      height: 40,
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscureText,
        style: const TextStyle(fontSize: 14, color: Color(0xFF344054)),
        decoration: InputDecoration(
          suffixIcon: suffixIcon,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(7),
            borderSide: const BorderSide(color: borderColor, width: 1),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(7),
            borderSide: const BorderSide(color: primaryGreen, width: 1.3),
          ),
        ),
      ),
    );
  }
}

// =====================================
// LOGO PLUS PILARCARE - LOGIN
// =====================================
class LoginPlusLogoPainter extends CustomPainter {
  final Color color;

  LoginPlusLogoPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final w = size.width;
    final h = size.height;

    final path = Path();

    path.moveTo(w * 0.40, h * 0.05);

    path.quadraticBezierTo(w * 0.30, h * 0.05, w * 0.30, h * 0.15);

    path.lineTo(w * 0.30, h * 0.40);
    path.lineTo(w * 0.05, h * 0.40);

    path.quadraticBezierTo(w * 0.00, h * 0.40, w * 0.00, h * 0.50);

    path.quadraticBezierTo(w * 0.00, h * 0.60, w * 0.10, h * 0.60);

    path.lineTo(w * 0.30, h * 0.60);
    path.lineTo(w * 0.30, h * 0.85);

    path.quadraticBezierTo(w * 0.30, h * 0.95, w * 0.40, h * 0.95);

    path.lineTo(w * 0.60, h * 0.95);

    path.quadraticBezierTo(w * 0.70, h * 0.95, w * 0.70, h * 0.85);

    path.lineTo(w * 0.70, h * 0.60);
    path.lineTo(w * 0.90, h * 0.60);

    path.quadraticBezierTo(w, h * 0.60, w, h * 0.50);

    path.quadraticBezierTo(w, h * 0.40, w * 0.90, h * 0.40);

    path.lineTo(w * 0.70, h * 0.40);
    path.lineTo(w * 0.70, h * 0.15);

    path.quadraticBezierTo(w * 0.70, h * 0.05, w * 0.60, h * 0.05);

    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant LoginPlusLogoPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
