import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../../core/config/routes.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../bloc/auth_bloc.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  StreamSubscription<AuthState>? _authSubscription;

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
  );

  @override
  void initState() {
    super.initState();
    _loadPrefilledName();
    _listenToAuthState();
  }

  Future<void> _loadPrefilledName() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final profileJson = prefs.getString('onboarding_profile');
      if (profileJson != null) {
        final profile = jsonDecode(profileJson) as Map<String, dynamic>;
        final savedName = profile['name'] as String?;
        if (savedName != null && savedName.trim().isNotEmpty && mounted) {
          setState(() {
            _nameController.text = savedName.trim();
          });
        }
      }
    } on Exception catch (_) {}
  }

  void _listenToAuthState() {
    final authBloc = context.read<AuthBloc>();
    _authSubscription = authBloc.stream.listen((state) {
      if (!mounted) {
        return;
      }
      if (state is AuthLoading) {
        setState(() => _isLoading = true);
      } else if (state is Authenticated) {
        setState(() => _isLoading = false);
        _navigateAfterAuth();
      } else if (state is AuthError) {
        setState(() => _isLoading = false);
        AppErrorFormatter.showFloatingSnackBar(
          context,
          error: state.message,
        );
      }
    });
  }

  Future<void> _navigateAfterAuth() async {
    final prefs = await SharedPreferences.getInstance();
    var hasCompletedOnboarding =
        prefs.getBool('onboarding_completed') ?? false;

    if (!hasCompletedOnboarding) {
      try {
        final currentUser = Supabase.instance.client.auth.currentUser;
        if (currentUser != null) {
          final response = await Supabase.instance.client
              .from('user_profiles')
              .select('user_id')
              .eq('user_id', currentUser.id)
              .limit(1);
          if (response is List && response.isNotEmpty) {
            await prefs.setBool('onboarding_completed', true);
            hasCompletedOnboarding = true;
          }
        }
      } on Exception catch (_) {}
    }

    if (!mounted) {
      return;
    }
    if (!hasCompletedOnboarding) {
      context.go(AppRoutes.onboarding);
    } else {
      context.go(AppRoutes.welcome);
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _handleBack() {
    HapticFeedback.lightImpact();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.login);
    }
  }

  Future<void> _handleSignUp() async {
    if (_isLoading) {
      return;
    }

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;

    if (name.isEmpty) {
      _showError('Please enter your full name');
      return;
    }

    if (email.isEmpty) {
      _showError('Please enter your email');
      return;
    }

    if (!_emailRegex.hasMatch(email)) {
      _showError('Please enter a valid email address');
      return;
    }

    if (password.isEmpty) {
      _showError('Please enter a password');
      return;
    }

    if (password.length < 8) {
      _showError('Password must be at least 8 characters');
      return;
    }

    if (password != confirmPassword) {
      _showError('Passwords do not match');
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final profileStr = prefs.getString('onboarding_profile');
      var profileMap = <String, dynamic>{};
      if (profileStr != null) {
        try {
          profileMap = jsonDecode(profileStr) as Map<String, dynamic>;
        } on Exception catch (_) {}
      }
      profileMap['name'] = name;
      await prefs.setString('onboarding_profile', jsonEncode(profileMap));
    } on Exception catch (_) {}

    if (!mounted) {
      return;
    }
    setState(() => _isLoading = true);
    context.read<AuthBloc>().add(SignUpRequested(email, password));
  }

  void _showError(String message) {
    AppErrorFormatter.showFloatingSnackBar(
      context,
      error: message,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 16),

                    // ── Top bar ──
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        CFIconButton(
                          icon: Icons.arrow_back_rounded,
                          onTap: _handleBack,
                        ),
                        const CFLogo(size: 30),
                      ],
                    ),

                    const SizedBox(height: 30),

                    // ── Display Heading ──
                    CFLabel('NEW ATHLETE', color: c.accentText),
                    const SizedBox(height: 8),
                    Text(
                      'JOIN CALFIT AI',
                      style: CFType.display(
                        42,
                        color: c.text,
                        weight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Start your personalized nutrition & performance plan.',
                      style: CFType.body(14, color: c.textMuted),
                    ),

                    const SizedBox(height: 30),

                    const CFLabel('FULL NAME'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      context,
                      controller: _nameController,
                      hintText: 'Your full name',
                      icon: Icons.person_outline_rounded,
                      textCapitalization: TextCapitalization.words,
                    ),

                    const SizedBox(height: 16),

                    const CFLabel('EMAIL'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      context,
                      controller: _emailController,
                      hintText: 'you@example.com',
                      icon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                    ),

                    const SizedBox(height: 16),

                    const CFLabel('PASSWORD'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      context,
                      controller: _passwordController,
                      hintText: 'Minimum 8 characters',
                      icon: Icons.lock_outline_rounded,
                      obscureText: _obscurePassword,
                      onToggleObscure: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),

                    const SizedBox(height: 16),

                    const CFLabel('CONFIRM PASSWORD'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      context,
                      controller: _confirmPasswordController,
                      hintText: 'Re-enter your password',
                      icon: Icons.lock_outline_rounded,
                      obscureText: _obscureConfirm,
                      onToggleObscure: () =>
                          setState(() => _obscureConfirm = !_obscureConfirm),
                    ),

                    const SizedBox(height: 28),

                    CFButton(
                      label: 'CREATE ACCOUNT',
                      loading: _isLoading,
                      onPressed: _handleSignUp,
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // ── Bottom sign-in prompt ──
            Container(
              decoration: BoxDecoration(
                color: c.bg,
                border: Border(top: BorderSide(color: c.borderSubtle)),
              ),
              padding: const EdgeInsets.fromLTRB(CF.pagePad, 14, CF.pagePad, 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Already have an account? ',
                    style: CFType.body(13.5, color: c.textMuted),
                  ),
                  GestureDetector(
                    onTap: () => context.go(AppRoutes.login),
                    child: Text(
                      'Sign In',
                      style: CFType.title(
                        13.5,
                        color: c.accentText,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(
    BuildContext context, {
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    bool obscureText = false,
    VoidCallback? onToggleObscure,
  }) {
    final c = context.cf;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      obscureText: obscureText,
      style: CFType.body(15, color: c.text, weight: FontWeight.w600),
      cursorColor: CF.volt,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: CFType.body(14, color: c.textFaint),
        prefixIcon: Icon(icon, color: c.textMuted, size: 20),
        suffixIcon: onToggleObscure != null
            ? IconButton(
                icon: Icon(
                  obscureText
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: c.textMuted,
                  size: 20,
                ),
                onPressed: onToggleObscure,
              )
            : null,
        filled: true,
        fillColor: c.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: const BorderSide(color: CF.volt, width: 1.8),
        ),
      ),
    );
  }
}
