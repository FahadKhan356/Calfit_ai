import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../../core/config/routes.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/app_error_formatter.dart';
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
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(AppColors.authBackground),
      body: SafeArea(
        child: Column(
          children: [
            // ── Scrollable content ──
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 20),

                    // ── Back button ──
                    GestureDetector(
                      onTap: _handleBack,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const Color(AppColors.backgroundLight),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 16,
                          color: Color(AppColors.authHeadline),
                        ),
                      ),
                    ),

                    const SizedBox(height: 26),

                    // ── Heading ──
                    const Text(
                      'Welcome Back',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        color: Color(AppColors.authHeadline),
                        height: 1.22,
                        letterSpacing: -0.3,
                      ),
                    ),

                    const SizedBox(height: 10),

                    const Text(
                      'Login to continue your fitness journey',
                      style: TextStyle(
                        fontSize: 14.5,
                        color: Color(AppColors.authBody),
                        height: 1.6,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0.1,
                      ),
                    ),

                    const SizedBox(height: 36),

                    // ── Email field ──
                    TextField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: InputDecoration(
                        hintText: 'Email',
                        prefixIcon: const Icon(
                          Icons.email_outlined,
                          color: Color(AppColors.authBody),
                          size: 22,
                        ),
                        filled: true,
                        fillColor: const Color(AppColors.backgroundLight),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(AppColors.authBorder),
                            width: 1.2,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(AppColors.authBorder),
                            width: 1.2,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(AppColors.authPurple),
                            width: 1.8,
                          ),
                        ),
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: const Color(AppColors.authBody).withValues(alpha: 0.7),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── Password field ──
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        hintText: 'Password',
                        prefixIcon: const Icon(
                          Icons.lock_outlined,
                          color: Color(AppColors.authBody),
                          size: 22,
                        ),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: const Color(AppColors.authBody),
                            size: 22,
                          ),
                          onPressed: () =>
                              setState(() => _obscurePassword = !_obscurePassword),
                        ),
                        filled: true,
                        fillColor: const Color(AppColors.backgroundLight),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(AppColors.authBorder),
                            width: 1.2,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(AppColors.authBorder),
                            width: 1.2,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: const BorderSide(
                            color: Color(AppColors.authPurple),
                            width: 1.8,
                          ),
                        ),
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: const Color(AppColors.authBody).withValues(alpha: 0.7),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ── Forgot Password ──
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () {},
                        child: const Text(
                          'Forgot Password?',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(AppColors.authPurple),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ── Sign In button ──
                    _AuthButton(
                      label: 'Sign In',
                      isLoading: _isLoading,
                      onTap: _handleSignIn,
                    ),

                    const SizedBox(height: 24),

                    // ── OR Divider ──
                    const Row(
                      children: [
                        Expanded(child: _DividerLine()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'OR',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(AppColors.authBody),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        Expanded(child: _DividerLine()),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // ── Social buttons ──
                    _SocialButton(
                      icon: Icons.g_mobiledata_rounded,
                      label: 'Continue with Google',
                      onTap: () {},
                    ),
                    const SizedBox(height: 14),
                    _SocialButton(
                      icon: Icons.apple_rounded,
                      label: 'Continue with Apple',
                      onTap: () {},
                    ),

                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),

            // ── Bottom sign-up prompt ──
            Container(
              color: const Color(AppColors.authBackground),
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Don't have an account? ",
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Color(AppColors.authBody),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => context.go(AppRoutes.signup),
                    child: const Text(
                      'Sign Up',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: Color(AppColors.authPurple),
                        fontWeight: FontWeight.w700,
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

// ── Auth Button ──
class _AuthButton extends StatelessWidget {
  const _AuthButton({
    required this.label,
    required this.onTap,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(AppColors.authPurpleLight),
            Color(AppColors.authPurpleDark),
          ],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(AppColors.authPurple).withValues(alpha: 0.38),
            blurRadius: 22,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          splashColor: Colors.white.withValues(alpha: 0.12),
          onTap: isLoading ? null : onTap,
          child: Center(
            child: isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
          ),
        ),
      ),
    );
}

// ── Social Button ──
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
  Widget build(BuildContext context) => Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        color: const Color(AppColors.backgroundLight),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(AppColors.authBorder),
          width: 1.2,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: const Color(AppColors.authHeadline)),
              const SizedBox(width: 10),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Color(AppColors.authHeadline),
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
}

// ── Divider Line ──
class _DividerLine extends StatelessWidget {
  const _DividerLine();

  @override
  Widget build(BuildContext context) => Container(
      height: 1.2,
      decoration: BoxDecoration(
        color: const Color(AppColors.authBorder).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(1),
      ),
    );
}
