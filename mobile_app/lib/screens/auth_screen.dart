import 'dart:async';
import 'package:flutter/material.dart';
import '../services/kitchen_store.dart';
import '../theme/app_theme.dart';

class AuthScreen extends StatefulWidget {
  final KitchenStore store;
  const AuthScreen({super.key, required this.store});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();
  final _pincodeCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _otpSent = false;
  bool _sending = false;
  String? _demoOtp;
  int _resendSec = 0;
  Timer? _timer;
  String? _errorText;

  @override
  void dispose() {
    _timer?.cancel();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _landmarkCtrl.dispose();
    _pincodeCtrl.dispose();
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
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      final code = await widget.store.requestOtp(_phoneCtrl.text.trim());
      setState(() {
        _otpSent = true;
        _demoOtp = code;
      });
      _startTimer();
    } catch (e) {
      setState(() => _errorText = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyAndEnter() async {
    if (_otpCtrl.text.trim().length < 4) {
      setState(() => _errorText = 'Please enter the 6-digit OTP sent to your phone.');
      return;
    }
    setState(() {
      _sending = true;
      _errorText = null;
    });
    try {
      await widget.store.verifyOtpAndLogin(
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        landmark: _landmarkCtrl.text.trim(),
        pincode: _pincodeCtrl.text.trim(),
        otp: _otpCtrl.text.trim(),
      );
    } catch (e) {
      setState(() => _errorText = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Pinterest-inspired Emerald Curved Hero + Overlapping Circular Dish Plate
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 54, 24, 78),
                  decoration: const BoxDecoration(
                    color: AppColors.emerald,
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(36)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              '🐒 THREE MONKEYS',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.coral,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              _otpSent ? 'Step 2 / 2' : 'Step 1 / 2',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        AppTheme.brandTagline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Fresh Veg, Non-Veg & Gym Nutrition Subscriptions',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: -52,
                  child: Container(
                    width: 116,
                    height: 116,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/images/veg_thali.jpg',
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 66),

            Padding(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 34),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Text(
                        _otpSent ? 'Verify Phone OTP' : 'Sign In & Delivery Details',
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Center(
                      child: Text(
                        _otpSent
                            ? 'Enter the 6-digit code sent to ${_phoneCtrl.text.trim()}'
                            : 'Tell us your name, phone & address to get started.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 22),

                    if (!_otpSent) ...[
                      _fieldLabel('Full Name'),
                      TextFormField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          hintText: 'e.g., Rohan Deshmukh',
                          prefixIcon: Icon(Icons.person_outline_rounded, color: AppColors.emerald),
                        ),
                        validator: (v) =>
                            (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
                      ),
                      const SizedBox(height: 14),

                      _fieldLabel('Phone Number'),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          hintText: '98765 43210',
                          prefixIcon: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              color: AppColors.white,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('+91',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: AppColors.emerald)),
                              ],
                            ),
                          ),
                        ),
                        validator: (v) {
                          final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                          return digits.length < 10 ? 'Enter a valid 10-digit mobile number' : null;
                        },
                      ),
                      const SizedBox(height: 14),

                      _fieldLabel('Delivery Address'),
                      TextFormField(
                        controller: _addressCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Flat / House No., Building, Street, Area',
                          prefixIcon: Icon(Icons.location_on_outlined, color: AppColors.emerald),
                        ),
                        validator: (v) => (v == null || v.trim().length < 6)
                            ? 'Enter complete delivery address'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _landmarkCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Landmark (optional)',
                                prefixIcon: Icon(Icons.near_me_outlined, size: 18, color: AppColors.emerald),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              controller: _pincodeCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: 'Pincode'),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      if (_demoOtp != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.warmCream,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.sms_outlined, color: AppColors.emerald),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'SMS Code: $_demoOtp',
                                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                                ),
                              ),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.emerald,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(999)),
                                ),
                                onPressed: () => setState(() => _otpCtrl.text = _demoOtp!),
                                child: const Text('Auto-fill', style: TextStyle(fontWeight: FontWeight.w700)),
                              ),
                            ],
                          ),
                        ),
                      _fieldLabel('6-Digit OTP'),
                      TextFormField(
                        controller: _otpCtrl,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 10,
                        ),
                        decoration: const InputDecoration(
                          hintText: '• • • • • •',
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: () => setState(() => _otpSent = false),
                            icon: const Icon(Icons.arrow_back_rounded, size: 16),
                            label: const Text('Edit Details'),
                          ),
                          TextButton(
                            onPressed: _resendSec == 0 && !_sending ? _sendOtp : null,
                            child: Text(_resendSec == 0 ? 'Resend OTP' : 'Resend in ${_resendSec}s'),
                          ),
                        ],
                      ),
                    ],

                    if (_errorText != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.coralLight,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _errorText!,
                          style: const TextStyle(color: AppColors.coral, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.emerald,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        onPressed: _sending ? null : (_otpSent ? _verifyAndEnter : _sendOtp),
                        child: _sending
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                              )
                            : Text(
                                _otpSent ? 'Verify OTP & Enter Kitchen' : 'Send OTP Verification',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.textPrimary),
      ),
    );
  }
}
