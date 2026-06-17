import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sms_autofill/sms_autofill.dart';
import 'home_page.dart';

class OtpScreen extends StatefulWidget {
  final String phoneNumber;
  final String fToken;
  final String otp; 

  const OtpScreen({
    super.key,
    required this.phoneNumber,
    required this.fToken,
    this.otp = '',
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final List<TextEditingController> _controllers =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;


  int _resendSeconds = 30;
  Timer? _resendTimer;

 static const String _apiUrl = 'https://truetickets.in/ai/api/m_api/';

  @override
  void initState() {
    super.initState();
    _startResendTimer();
    _listenForSmsOtp();
  }

  @override
  void dispose() {
    for (var c in _controllers) c.dispose();
    for (var f in _focusNodes) f.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  // ─── Resend countdown ─────────────────────────────────────────────────────
  void _startResendTimer() {
    _resendSeconds = 30;
    _resendTimer?.cancel();
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_resendSeconds == 0) {
        timer.cancel();
      } else {
        if (mounted) setState(() => _resendSeconds--);
      }
    });
  }

  void _listenForSmsOtp() {
    // SmsAutoFill().listenForCode();   // ← uncomment after adding package
    // SmsAutoFill().code.listen((code) {
    //   if (code.length == 6) _fillOtpFields(code);
    // });
  }

  void _fillOtpFields(String code) {
    for (int i = 0; i < 6 && i < code.length; i++) {
      _controllers[i].text = code[i];
    }
    setState(() {});
    _verifyOtp();
  }

  String get _otpCode => _controllers.map((c) => c.text).join();

  // ─── Verify OTP API call ──────────────────────────────────────────────────
  Future<void> _verifyOtp() async {
    if (_otpCode.length != 6) {
      _showError('Please enter the complete 6-digit OTP');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final lt = prefs.getDouble('lt') ?? 0.0;
      final ln = prefs.getDouble('ln') ?? 0.0;
      final deviceId = prefs.getString('device_id') ?? '';
      final cid = prefs.getInt('cid') ?? 21472147;

      final Map<String, String> requestBody = {
        'cid': cid.toString(),
        'ln': ln.toString(),
        'lt': lt.toString(),
        'device_id': deviceId,
        'type': '1101',
        'mobile': widget.phoneNumber,
        'otp': _otpCode,
        'token': widget.fToken,
      };

      debugPrint('--- VERIFY OTP REQUEST ---');
      debugPrint('URL: $_apiUrl');
      debugPrint('Body Parameters: $requestBody');

      final response = await http.post(
        Uri.parse(_apiUrl),
        body: requestBody,
      );

      debugPrint('--- VERIFY OTP RESPONSE ---');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Body: ${response.body}');

      if (!mounted) return;

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200 && data['error'] == false) {
        // ── Persist auth token and user details ──────────────────────────────
        final details = data['details'] as Map<String, dynamic>? ?? {};

        await prefs.setString('auth_token', data['token']?.toString() ?? '');
        await prefs.setInt('user_id', data['user_id'] ?? 0);
        await prefs.setString('user_cid', data['cid']?.toString() ?? '');
        await prefs.setString('user_name', details['name']?.toString() ?? '');
        await prefs.setString('user_email', details['email']?.toString() ?? '');
        await prefs.setBool('is_logged_in', true);

        if (!mounted) return;

        // Clear back stack and navigate to Home
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => HomePage()),
          (route) => false,
        );
      } else {
        _showError(data['message']?.toString() ?? 'Invalid OTP. Please try again.');
      }
    } catch (e) {
      _showError('Network error. Please check your connection.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ─── Resend OTP ────────────────────────────────────────────────────────────
  Future<void> _resendOtp() async {
    if (_resendSeconds > 0) return;

    setState(() => _isLoading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final lt = prefs.getDouble('lt') ?? 0.0;
      final ln = prefs.getDouble('ln') ?? 0.0;
      final deviceId = prefs.getString('device_id') ?? '';
      final cid = prefs.getInt('cid') ?? 21472147;

      final String appSignature = await SmsAutoFill().getAppSignature;

      final response = await http.post(
        Uri.parse(_apiUrl),
        body: {
          'cid': cid.toString(),
          'ln': ln.toString(),
          'lt': lt.toString(),
          'device_id': deviceId,
          'type': '1100',
          'mobile': widget.phoneNumber,
          'app_signature': appSignature,
        },
      );

      if (!mounted) return;

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200 && data['error'] == false) {
        await prefs.setString('f_token', data['f_token'] ?? '');

        if (!mounted) return;
        _startResendTimer();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('OTP resent successfully'),
            backgroundColor: Color(0xFF0D47A1),
          ),
        );
      } else {
        _showError(data['error_msg']?.toString() ?? 'Failed to resend OTP.');
      }
    } catch (e) {
      _showError('Network error. Please check your connection.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final isTablet = screenWidth > 600;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF2D3748)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: isTablet ? 40.0 : 24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D47A1).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.security_rounded,
                          size: 64,
                          color: Color(0xFF0D47A1),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Verification Code',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF0B2545),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We have sent a 6-digit code to\n+91 ${widget.phoneNumber}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 40),
                    // OTP fields row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: List.generate(6, (index) {
                        return SizedBox(
                          width: 48,
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: TextFormField(
                              controller: _controllers[index],
                              focusNode: _focusNodes[index],
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              maxLength: 1,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B2545),
                              ),
                              decoration: InputDecoration(
                                counterText: '',
                                border: InputBorder.none,
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFE2E8F0),
                                    width: 1.0,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: const BorderSide(
                                    color: Color(0xFF0D47A1),
                                    width: 1.5,
                                  ),
                                ),
                              ),
                              onChanged: (value) {
                                if (value.isNotEmpty) {
                                  if (index < 5) {
                                    FocusScope.of(context).requestFocus(_focusNodes[index + 1]);
                                  } else {
                                    _focusNodes[index].unfocus();
                                  }
                                } else {
                                  if (index > 0) {
                                    FocusScope.of(context).requestFocus(_focusNodes[index - 1]);
                                  }
                                }
                              },
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 40),
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _verifyOtp,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D47A1),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'Verify & Proceed',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Resend button with countdown
                    TextButton(
                      onPressed: _resendSeconds == 0 ? _resendOtp : null,
                      child: _resendSeconds > 0
                          ? Text(
                              'Resend Code in $_resendSeconds s',
                              style: TextStyle(
                                color: Colors.grey.shade500,
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            )
                          : const Text(
                              'Resend Code',
                              style: TextStyle(
                                color: Color(0xFF0D47A1),
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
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
}