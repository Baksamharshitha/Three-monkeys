import 'dart:async';
import 'package:flutter/material.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';
import '../widgets/food_serving_animations.dart';
import 'open_map_picker_screen.dart';

class AuthScreen extends StatefulWidget {
  final KitchenStore store;
  const AuthScreen({super.key, required this.store});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  void _openAuthSheet({required bool isRegister}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.loginCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (_) => _OtpAuthModalSheet(
        store: widget.store,
        initialRegisterMode: isRegister,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.navyDeep,
      body: Stack(
        children: [
          // Vivid South Indian Brass Thali Photo adjusted higher right beneath the shortened cream wave
          Positioned(
            top: size.height * 0.30,
            left: 0,
            right: 0,
            bottom: size.height * 0.11,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset(
                  'assets/images/auth_bg_thali.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
                // Gradient fade ONLY near the bottom button bar so the upper thali sits vivid & bright
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.62, 0.84, 1.0],
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        AppColors.navyDeep.withValues(alpha: 0.86),
                        AppColors.navyDeep,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Upper Warm Cream Area with shortened length & diagonal curve tucked just below the tagline!
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ClipPath(
              clipper: _ReferenceCreamWaveClipper(),
              child: Container(
                height: size.height * 0.49,
                color: AppColors.loginCream,
              ),
            ),
          ),

          // Top-Right Dark Navy Organic Corner Blob
          Positioned(
            top: 0,
            right: 0,
            child: ClipPath(
              clipper: _TopRightBlobClipper(),
              child: Container(
                width: size.width * 0.42,
                height: size.height * 0.19,
                color: AppColors.navyDeep,
              ),
            ),
          ),

          // Bottom-Right Navy Organic Wave Curve behind CTA
          Positioned(
            bottom: 0,
            right: 0,
            child: IgnorePointer(
              child: ClipPath(
                clipper: _BottomRightWaveClipper(),
                child: Container(
                  width: size.width * 0.54,
                  height: size.height * 0.36,
                  color: AppColors.navyDeep,
                ),
              ),
            ),
          ),

          // Foreground: Borderless Blue Logo + Tagline + Curve Right Below + Food Higher + Get Started
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 8, 26, 22),
              child: Column(
                children: [
                  const SizedBox(height: 8),

                  // Borderless Three Monkeys artwork directly on warm cream
                  PlatedEntrance(
                    child: SizedBox(
                      width: 215,
                      height: 174,
                      child: Image.asset(
                        'assets/images/logo_hero_noborder.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),

                  const SizedBox(height: 4),

                  // Editorial Tagline & orange underline right above the sweeping curve cut
                  PlatedEntrance(
                    delayMs: 120,
                    child: Column(
                      children: [
                        Text(
                          'Ancient Recipes\nin Modern Hands',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: AppColors.navyDeep,
                            height: 1.22,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 54,
                          height: 2.2,
                          decoration: BoxDecoration(
                            color: AppColors.ctaOrange,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Subtle rising steam animation rising gently above the raised brass thali
                  const RisingSteamOverlay(
                    width: 150,
                    height: 44,
                    color: Colors.white,
                  ),

                  const SizedBox(height: 120),

                  // Warm Ember "Get Started ->" Pill CTA matching reference
                  PlatedEntrance(
                    delayMs: 220,
                    child: SizedBox(
                      width: 258,
                      height: 52,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.ctaOrange,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          elevation: 8,
                          shadowColor: Colors.black.withValues(alpha: 0.35),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: () => _openAuthSheet(isRegister: true),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Get Started',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Already have an account? ',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _openAuthSheet(isRegister: false),
                        child: const Text(
                          'Sign In',
                          style: TextStyle(
                            color: AppColors.amber,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpAuthModalSheet extends StatefulWidget {
  final KitchenStore store;
  final bool initialRegisterMode;

  const _OtpAuthModalSheet({
    required this.store,
    required this.initialRegisterMode,
  });

  @override
  State<_OtpAuthModalSheet> createState() => _OtpAuthModalSheetState();
}

class _OtpAuthModalSheetState extends State<_OtpAuthModalSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  late bool _isRegisterMode;
  bool _sending = false;
  String? _demoOtp;
  int _resendSec = 0;
  Timer? _timer;
  String? _errorText;
  double? _selectedLat;
  double? _selectedLng;
  double? _selectedDistKm;
  String _selectedLandmark = '';
  String _selectedPincode = '';

  @override
  void initState() {
    super.initState();
    _isRegisterMode = widget.initialRegisterMode;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _resendSec = 45);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendSec <= 1) {
        t.cancel();
        if (mounted) setState(() => _resendSec = 0);
      } else {
        if (mounted) setState(() => _resendSec--);
      }
    });
  }

  Future<void> _sendOtp() async {
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 10) {
      setState(() => _errorText = 'Please enter a valid 10-digit mobile number.');
      return;
    }
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      final code = await widget.store.requestOtp(
        phone,
        mode: _isRegisterMode ? 'register' : 'login',
      );
      setState(() => _demoOtp = code);
      _startTimer();
    } on NotRegisteredException catch (e) {
      _timer?.cancel();
      _otpCtrl.clear();
      setState(() {
        _demoOtp = null;
        _resendSec = 0;
        _isRegisterMode = true;
        _errorText = '${e.message} Please complete your registration below.';
      });
    } catch (e) {
      setState(() => _errorText = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickOnOpenMap() async {
    final result = await Navigator.of(context).push<MapLocationResult>(
      MaterialPageRoute(
        builder: (_) => OpenMapPickerScreen(
          store: widget.store,
          initialLat: _selectedLat,
          initialLng: _selectedLng,
          initialAddress: _addressCtrl.text.trim(),
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _addressCtrl.text = result.address;
      _selectedLandmark = result.landmark;
      _selectedPincode = result.pincode;
      _selectedLat = result.latitude;
      _selectedLng = result.longitude;
      _selectedDistKm = result.distanceKm;
      _errorText = null;
    });
  }

  Future<void> _submitAuth() async {
    if (_isRegisterMode && !_formKey.currentState!.validate()) return;
    if (_isRegisterMode && _selectedLat != null && _selectedLng != null) {
      final dist = KitchenStore.distanceKmFromKitchen(_selectedLat!, _selectedLng!);
      if (dist > KitchenStore.deliveryRadiusKm) {
        setState(() => _errorText = KitchenStore.comingSoonMessage(dist));
        return;
      }
    }
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 10) {
      setState(() => _errorText = 'Please enter your 10-digit mobile number.');
      return;
    }
    if (_otpCtrl.text.trim().length < 4) {
      setState(() => _errorText = 'Please enter the 6-digit OTP.');
      return;
    }
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      await widget.store.verifyOtpAndLogin(
        name: _nameCtrl.text.trim(),
        phone: phone,
        address: _addressCtrl.text.trim(),
        landmark: _selectedLandmark,
        pincode: _selectedPincode,
        latitude: _selectedLat,
        longitude: _selectedLng,
        otp: _otpCtrl.text.trim(),
        mode: _isRegisterMode ? 'register' : 'login',
      );
      if (mounted && widget.store.user != null) {
        Navigator.of(context).pop();
      }
    } on NotRegisteredException catch (e) {
      _timer?.cancel();
      _otpCtrl.clear();
      setState(() {
        _demoOtp = null;
        _resendSec = 0;
        _errorText = '${e.message} Please complete your registration below.';
        _isRegisterMode = true;
      });
    } catch (e) {
      setState(() => _errorText = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  InputDecoration _luxuryInput(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: Icon(icon, size: 19, color: AppColors.royalBlue),
      filled: true,
      fillColor: AppColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.royalBlue, width: 1.4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.loginCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          22,
          14,
          22,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.navyDeep.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Refined Logo Emblem + Playfair Display Header
                Center(
                  child: Container(
                    width: 52,
                    height: 52,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Image.asset('assets/images/app_logo_icon.png', fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _isRegisterMode ? 'Create Your Account' : 'Welcome Back',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: AppColors.navyDeep,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isRegisterMode
                      ? 'Add your delivery details for daily 1:00 PM meals.'
                      : 'Sign in with your mobile number to continue.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 20),

                if (_isRegisterMode) ...[
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: AppColors.navyDeep),
                    decoration: _luxuryInput('Full Name', Icons.person_outline_rounded),
                    validator: (v) =>
                        (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                  ),
                  const SizedBox(height: 11),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.royalBlue,
                      backgroundColor: AppColors.skyLight,
                      side: const BorderSide(color: AppColors.royalBlue, width: 1.1),
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _pickOnOpenMap,
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: Text(
                      _selectedDistKm == null
                          ? 'Pick Address on OpenStreetMap (6 km Madhapur)'
                          : 'Pinned ${_selectedDistKm!.toStringAsFixed(2)} km from Madhapur (Tap to Change)',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 9),
                  TextFormField(
                    controller: _addressCtrl,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: AppColors.navyDeep),
                    decoration: _luxuryInput('Delivery Address (Madhapur 6 km zone)', Icons.location_on_outlined),
                    validator: (v) =>
                        (v == null || v.trim().length < 2) ? 'Enter delivery address' : null,
                  ),
                  const SizedBox(height: 11),
                ],

                // Phone Field + Embedded Compact Request OTP Action
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: AppColors.navyDeep),
                  decoration: _luxuryInput('Enter Mobile Number', Icons.phone_android_rounded),
                ),
                const SizedBox(height: 11),

                SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.royalBlue,
                      backgroundColor: AppColors.white,
                      side: const BorderSide(color: AppColors.royalBlue, width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: _sending ? null : _sendOtp,
                    child: Text(
                      _resendSec > 0 ? 'Resend OTP (${_resendSec}s)' : 'Request OTP',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),

                if (_demoOtp != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.skyLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'Verification Code: $_demoOtp',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.royalBlue,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 12),
                TextFormField(
                  controller: _otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 7,
                    color: AppColors.navyDeep,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Enter 6-Digit OTP',
                    hintStyle: const TextStyle(
                      letterSpacing: 0.4,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                    filled: true,
                    fillColor: AppColors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: AppColors.royalBlue, width: 1.4),
                    ),
                  ),
                ),

                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorText!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.nonVegRed,
                      fontWeight: FontWeight.w500,
                      fontSize: 12.5,
                    ),
                  ),
                ],

                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navyDeep,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                    ),
                    onPressed: _sending ? null : _submitAuth,
                    child: _sending
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                          )
                        : Text(
                            _isRegisterMode ? 'Verify OTP & Register' : 'Sign In',
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                          ),
                  ),
                ),

                const SizedBox(height: 10),
                Center(
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        _isRegisterMode = !_isRegisterMode;
                        _errorText = null;
                      });
                    },
                    child: Text(
                      _isRegisterMode
                          ? 'Already have an account? Sign In'
                          : "Don't have an account? Get Started",
                      style: const TextStyle(
                        color: AppColors.royalBlue,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopRightBlobClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(size.width * 0.22, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.94)
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.66,
        size.width * 0.14,
        size.height * 0.50,
        size.width * 0.22,
        0,
      )
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _ReferenceCreamWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    // Sweeping organic diagonal curve positioned right beneath the tagline & orange underline
    final path = Path()
      ..lineTo(0, size.height * 0.82)
      ..cubicTo(
        size.width * 0.34,
        size.height * 0.80,
        size.width * 0.64,
        size.height * 1.02,
        size.width,
        size.height * 0.68,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _BottomRightWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()
      ..moveTo(size.width, size.height * 0.10)
      ..cubicTo(
        size.width * 0.58,
        size.height * 0.22,
        size.width * 0.42,
        size.height * 0.62,
        size.width * 0.05,
        size.height,
      )
      ..lineTo(size.width, size.height)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
