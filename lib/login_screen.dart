import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:sms_autofill/sms_autofill.dart';
import 'otp_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  String _appSignature = '';

  static const String _apiUrl = 'https://truetickets.in/ai/api/m_api/';
  static const int _cid = 21472147;

  @override
  void initState() {
    super.initState();
    _loadAppSignature();
  }

  Future<void> _loadAppSignature() async {
    try {
      final sig = await SmsAutoFill().getAppSignature;
      if (mounted) {
        setState(() {
          _appSignature = sig;
        });
      }
    } catch (e) {
      debugPrint('Error getting app signature: $e');
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  // ─── Get device ID ─────────────────────────────────────────────────────────
  Future<String> _getDeviceId() async {
    final deviceInfo = DeviceInfoPlugin();
    if (Theme.of(context).platform == TargetPlatform.android) {
      final androidInfo = await deviceInfo.androidInfo;
      if (androidInfo.id.isEmpty || androidInfo.id == 'unknown') {
        throw Exception('Unable to dynamically resolve Android Device ID');
      }
      return androidInfo.id;
    } else if (Theme.of(context).platform == TargetPlatform.iOS) {
      final iosInfo = await deviceInfo.iosInfo;
      final identifier = iosInfo.identifierForVendor;
      if (identifier == null || identifier.isEmpty || identifier == 'unknown') {
        throw Exception('Unable to dynamically resolve iOS Device ID');
      }
      return identifier;
    }
    throw Exception('Unsupported Platform Device ID');
  }

  // ─── Get location ──────────────────────────────────────────────────────────
  Future<Map<String, double>?> _getLocation() async {
    try {
      // 1. Force location services activation check
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Direct to settings to turn GPS on
        await Geolocator.openLocationSettings();
        return null;
      }

      // 2. Resolve permissions
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
        return null;
      }
      
      // 3. Query current location
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium, 
        timeLimit: const Duration(seconds: 7),
      );
      return {'lat': position.latitude, 'lng': position.longitude};
    } catch (e) {
      debugPrint('Geolocator getCurrentPosition failed: $e. Attempting last known position...');
      try {
        final lastPosition = await Geolocator.getLastKnownPosition();
        if (lastPosition != null) {
          return {'lat': lastPosition.latitude, 'lng': lastPosition.longitude};
        }
      } catch (_) {}
      return null;
    }
  }

  // ─── Send OTP API call
  Future<void> _sendOtp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);

    try {
      // Show a quick indicator that we are verifying location
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Verifying location details...'),
          duration: Duration(seconds: 1),
        ),
      );
      
      final location = await _getLocation();

      if (location == null) {
        setState(() => _isLoading = false);
        _showError('Location access is required. Please enable location permissions in settings.');
        return;
      }

      final deviceId = await _getDeviceId();
      final mobile = _phoneController.text.trim();

      final Map<String, String> requestBody = {
        'cid': _cid.toString(),
        'ln': location['lng'].toString(),
        'lt': location['lat'].toString(),
        'device_id': deviceId,
        'type': '1100',
        'mobile': mobile,
        'app_signature': _appSignature,
      };

      debugPrint('--- SEND OTP REQUEST ---');
      debugPrint('URL: $_apiUrl');
      debugPrint('Body Parameters: $requestBody');

      final response = await http.post(
        Uri.parse(_apiUrl),
        body: requestBody,
      );

      debugPrint('--- SEND OTP RESPONSE ---');
      debugPrint('Status Code: ${response.statusCode}');
      debugPrint('Response Body: ${response.body}');

      if (!mounted) return;

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (response.statusCode == 200 && data['error'] == false) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setDouble('lt', location['lat']!);
        await prefs.setDouble('ln', location['lng']!);
        await prefs.setString('device_id', deviceId);
        await prefs.setString('f_token', data['f_token'] ?? '');
        await prefs.setString('mobile', mobile);
        await prefs.setInt('cid', _cid);

        if (!mounted) return;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OtpScreen(
              phoneNumber: mobile,
              fToken: data['f_token'] ?? '',
              otp: data['otp']?.toString() ?? '',   
            ),
          ),
        );
      } else {
        _showError(data['error_msg']?.toString() ?? 'Failed to send OTP. Please try again.');
      }
    } catch (e) {
      debugPrint('Error sending OTP exception: $e');
      _showError('Network error. Please check your connection: $e');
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
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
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
                    // Illustration/Logo space
                    Center(
                      child: Image.asset(
                        'assets/logo.png',
                        height: 90,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D47A1).withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.business_center_rounded,
                              size: 48,
                              color: Color(0xFF0D47A1),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Welcome Back',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF0B2545),
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Enter your mobile number to sign in or register',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 40),
                    // Phone input field
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        maxLength: 10,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1,
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: 'Mobile Number',
                          prefixIcon: const Icon(Icons.phone_android_rounded, color: Color(0xFF0D47A1)),
                          prefixText: '+91 ',
                          prefixStyle: const TextStyle(
                            color: Color(0xFF0B2545),
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 15,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                          border: InputBorder.none,
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                              width: 1.0,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFF0D47A1),
                              width: 1.5,
                            ),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Colors.redAccent,
                              width: 1.0,
                            ),
                          ),
                          focusedErrorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Colors.redAccent,
                              width: 1.5,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter mobile number';
                          }
                          if (value.trim().length != 10) {
                            return 'Enter a valid 10-digit number';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 56,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _sendOtp,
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
                                'Send OTP',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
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