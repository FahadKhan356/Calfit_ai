import 'dart:async';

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

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  StreamSubscription<AuthState>? _authSubscription;

  static final RegExp _emailRegex = RegExp(
    r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
  );

  @override
  void initState() {
    super.initState();
    _listenToAuthState();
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

  /// After sign-in: if the user hasn't completed onboarding, send them through
  /// the personalization flow first; otherwise go straight to Home.
  /// Also checks DB for existing profile (handles reinstall case where
  /// SharedPreferences is wiped but DB still has data).
  Future<void> _navigateAfterAuth() async {
    final prefs = await SharedPreferences.getInstance();
    var hasCompletedOnboarding =
        prefs.getBool('onboarding_completed') ?? false;

    if (!hasCompletedOnboarding) {
      // Check DB — user may have completed onboarding before reinstall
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
      context.go(AppRoutes.home);
    }
  }

  void _handleBack() {
    HapticFeedback.lightImpact();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.onboarding);
    }
  }

  Future<void> _handleSignIn() async {
    if (_isLoading) {
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty) {
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: 'Please enter your email',
      );
      return;
    }

    if (!_emailRegex.hasMatch(email)) {
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: 'Please enter a valid email address',
      );
      return;
    }

    if (password.isEmpty) {
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: 'Please enter your password',
      );
      return;
    }

    setState(() => _isLoading = true);
    context.read<AuthBloc>().add(SignInRequested(email, password));
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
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

                    const SizedBox(height: 32),

                    // ── Display Heading ──
                    CFLabel('ATHLETE ACCESS', color: c.accentText),
                    const SizedBox(height: 8),
                    Text(
                      'WELCOME BACK',
                      style: CFType.display(
                        42,
                        color: c.text,
                        weight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Log in to continue your fitness and nutrition plan.',
                      style: CFType.body(14, color: c.textMuted),
                    ),

                    const SizedBox(height: 32),

                    // ── Email field ──
                    const CFLabel('EMAIL'),
                    const SizedBox(height: 8),
                    _AuthInputField(
                      controller: _emailController,
                      hintText: 'you@example.com',
                      icon: Icons.mail_outline_rounded,
                      keyboardType: TextInputType.emailAddress,
                    ),

                    const SizedBox(height: 18),

                    // ── Password field ──
                    const CFLabel('PASSWORD'),
                    const SizedBox(height: 8),
                    _AuthInputField(
                      controller: _passwordController,
                      hintText: 'Enter your password',
                      icon: Icons.lock_outline_rounded,
                      obscureText: _obscurePassword,
                      onToggleObscure: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),

                    const SizedBox(height: 8),

                    // ── Forgot Password ──
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {},
                        style: TextButton.styleFrom(
                          foregroundColor: c.accentText,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 8,
                          ),
                        ),
                        child: Text(
                          'Forgot Password?',
                          style: CFType.title(
                            13,
                            color: c.accentText,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ── Sign In button ──
                    CFButton(
                      label: 'SIGN IN',
                      loading: _isLoading,
                      onPressed: _handleSignIn,
                    ),

                    const SizedBox(height: 24),

                    // ── OR Divider ──
                    Row(
                      children: [
                        Expanded(child: Container(height: 1, color: c.border)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: CFLabel('OR', color: c.textFaint, size: 11),
                        ),
                        Expanded(child: Container(height: 1, color: c.border)),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ── Social buttons ──
                    _SocialButton(
                      icon: Icons.g_mobiledata_rounded,
                      label: 'Continue with Google',
                      onTap: () {},
                    ),
                    const SizedBox(height: 12),
                    _SocialButton(
                      icon: Icons.apple_rounded,
                      label: 'Continue with Apple',
                      onTap: () {},
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // ── Bottom sign-up prompt ──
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
                    "Don't have an account? ",
                    style: CFType.body(13.5, color: c.textMuted),
                  ),
                  GestureDetector(
                    onTap: () => context.go(AppRoutes.signup),
                    child: Text(
                      'Sign Up',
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
}

class _AuthInputField extends StatelessWidget {
  const _AuthInputField({
    required this.controller,
    required this.hintText,
    required this.icon,
    this.keyboardType,
    this.obscureText = false,
    this.onToggleObscure,
  });

  final TextEditingController controller;
  final String hintText;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscureText;
  final VoidCallback? onToggleObscure;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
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

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(CF.rButton),
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: c.text),
            const SizedBox(width: 10),
            Text(
              label,
              style: CFType.title(14, color: c.text, weight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
