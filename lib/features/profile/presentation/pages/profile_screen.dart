import 'package:fitfuel_ai/core/config/routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/datasources/supabase_remote_datasource.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/repositories/meal_repository.dart';
import '../../../../core/domain/repositories/subscription_repository.dart';
import '../../../../core/domain/repositories/user_repository.dart';
import '../../../../core/domain/repositories/water_repository.dart';
import '../../../../core/domain/repositories/weight_repository.dart';
import '../../../../core/services/avatar_uploader.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/services/streak_service.dart';
import '../../../../core/services/water_goal_resolver.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../core/utils/weight_progress_calculator.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../data/models/user_profile_model.dart';

/// Calories + protein consumed, computed from today's meal log. Used by the
/// "Today's Goals" card, which resolves both in a single pass over the meals.
class _MealTotals {
  const _MealTotals(this.calories, this.protein);

  final int calories;
  final double protein;
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  // Today's goal live data (defaults shown until async fetch resolves).
  int _waterGoalMl = WaterGoalResolver.defaultWaterMl;
  int _waterConsumedMl = 0;
  int _calorieGoal = 2000;
  int _calorieConsumed = 0;
  double _proteinGoal = 120;
  double _proteinConsumed = 0;
  String? _avatarUrl;
  bool _changingPhoto = false;
  int _streak = 0;
  bool _streakTodayActive = false;
  String? _profileName;

  // Live account data.
  final GlobalKey _settingsKey = GlobalKey();
  bool _isPremium = false;
  String? _goalTypeTitle;
  int? _gamificationLevel;
  String? _gamificationTier;

  // Weight-lost metric: real delta from `weight_entries`.
  String _weightLabel = 'WEIGHT LOST';
  String _weightValue = '0.0';
  String _weightSubtitle = 'No weight logs yet';

  @override
  void initState() {
    super.initState();
    _listenToAuthState();
    // Tiles (weight lost, today's goals) are shared with Home / Weight Tracker.
    // Re-fetch them whenever another screen writes new data so this tab never
    // shows a stale value after the user navigates back to it.
    HomeDataRefreshNotifier.instance.addListener(_onExternalRefresh);
    _loadTodayGoals();
    _loadProfileAvatar();
    _loadMembership();
    _loadWeightMetric();
    _loadGamification();
  }

  /// Fetches today's targets and totals so the "Today's Goals" card shows real
  /// data (consistently with the home screen / water tracker).
  Future<void> _loadTodayGoals() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }

    final wRepo = sl<WaterRepository>();
    final mRepo = sl<MealRepository>();
    final today = DateTime.now();

    final goalsFuture = _resolveGoalTargets(user.id);

    final results = await Future.wait<Object>([
      WaterGoalResolver.resolve(user.id),
      _sumWaterToday(wRepo, user.id, today),
      _sumMealsToday(mRepo, user.id, today),
    ]);
    await goalsFuture;

    if (!mounted) {
      return;
    }
    final mealTotals = results[2] as _MealTotals;
    setState(() {
      _waterGoalMl = results[0] as int;
      _waterConsumedMl = results[1] as int;
      _calorieConsumed = mealTotals.calories;
      _proteinConsumed = mealTotals.protein;
    });
  }

  /// Millilitres of water logged today; 0 when the lookup fails.
  Future<int> _sumWaterToday(
    WaterRepository repo,
    String userId,
    DateTime day,
  ) async {
    try {
      final entries = await repo.getWaterEntries(userId, day);
      return entries.fold<int>(0, (s, e) => s + e.amountMl);
    } on Object {
      return 0;
    }
  }

  /// Calories + protein from today's meals; zeroes when the lookup fails.
  Future<_MealTotals> _sumMealsToday(
    MealRepository repo,
    String userId,
    DateTime day,
  ) async {
    try {
      final meals = await repo.getMealsByDate(userId, day);
      var calories = 0;
      var protein = 0.0;
      for (final meal in meals) {
        calories += meal.totalCalories;
        for (final item in meal.items) {
          protein += item.protein;
        }
      }
      return _MealTotals(calories, protein);
    } on Object {
      return const _MealTotals(0, 0);
    }
  }

  /// Populates calorie/protein goals and the health-goal label from the goals
  /// table.
  Future<void> _resolveGoalTargets(String userId) async {
    try {
      final goals = await sl<UserRepository>().getUserGoals(userId);
      final cal = goals?.targetCalories ?? 0;
      final prot = goals?.targetProtein ?? 0;
      final goalType = goals?.goalType;
      if (!mounted) {
        return;
      }
      setState(() {
        if (cal > 0) {
          _calorieGoal = cal;
        }
        if (prot > 0) {
          _proteinGoal = prot;
        }
        if (goalType != null && goalType.isNotEmpty) {
          _goalTypeTitle = _titleCase(goalType);
        }
      });
    } on Object {
      // Keep defaults on error.
    }
  }

  /// `weight_loss` -> `Weight Loss`.
  String _titleCase(String value) => value
      .split('_')
      .map((word) =>
          word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');

  /// Loads the user's profile photo URL and streak.
  Future<void> _loadProfileAvatar() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }
    try {
      final profile = await sl<UserRepository>().getUserProfile(user.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _avatarUrl = profile?.avatarUrl;
        _profileName = profile?.name;
        final profileGoalType = profile?.goalType;
        if (_goalTypeTitle == null &&
            profileGoalType != null &&
            profileGoalType.isNotEmpty) {
          _goalTypeTitle = _titleCase(profileGoalType);
        }
      });
    } on Object {
      // Keep fallback state.
    }
    try {
      final info = await StreakService.compute(user.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _streak = info.current;
        _streakTodayActive = info.todayActive;
      });
    } on Object {
      // Keep default streak.
    }
  }

  /// Membership state for the pill + "Premium Subscription" tile.
  Future<void> _loadMembership() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }
    try {
      final active = await sl<SubscriptionRepository>().isSubscribed(user.id);
      if (!mounted) {
        return;
      }
      setState(() => _isPremium = active);
    } on Object {
      // Keep default membership.
    }
  }

  /// Real level / tier from the `gamification` table behind the name.
  Future<void> _loadGamification() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }
    try {
      final data =
          await sl<SupabaseRemoteDataSource>().getGamification(user.id);
      if (!mounted || data == null) {
        return;
      }
      setState(() {
        _gamificationLevel = (data['level'] as num?)?.toInt();
        _gamificationTier = data['tier'] as String?;
      });
    } on Object {
      // Keep default level line.
    }
  }

  /// Real weight delta between the user's first and latest weight log.
  Future<void> _loadWeightMetric() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }
    try {
      final history = await sl<WeightRepository>().getWeightHistory(user.id);
      if (!mounted) {
        return;
      }
      final progress = WeightProgressCalculator.fromEntries(history);

      setState(() {
        if (progress == null) {
          _weightLabel = 'WEIGHT LOST';
          _weightValue = '0.0';
          _weightSubtitle = 'No weight logs yet';
        } else if (!progress.hasBaseline) {
          _weightLabel = 'WEIGHT LOST';
          _weightValue = '0.0';
          _weightSubtitle = 'First log ${_monthYear(progress.since)}';
        } else {
          _weightLabel = progress.gained ? 'WEIGHT GAINED' : 'WEIGHT LOST';
          _weightValue = progress.changeKg.abs().toStringAsFixed(1);
          _weightSubtitle = progress.hasChange
              ? 'Since ${_monthYear(progress.since)}'
              : 'Holding steady since ${_monthYear(progress.since)}';
        }
      });
    } on Object {
      // Keep default weight metric.
    }
  }

  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String _monthYear(DateTime? date) => date == null
      ? 'your first log'
      : '${_months[date.month - 1]} ${date.year}';

  /// Display name: saved profile name -> auth metadata -> email prefix ->
  /// friendly default.
  String get _displayName {
    final saved = _profileName?.trim();
    if (saved != null && saved.isNotEmpty) {
      return saved;
    }

    final user = Supabase.instance.client.auth.currentUser;
    final meta = user?.userMetadata;
    final fromMeta = meta?['full_name'] ?? meta?['name'];
    if (fromMeta is String && fromMeta.trim().isNotEmpty) {
      return fromMeta.trim();
    }

    final email = user?.email ?? '';
    if (email.contains('@')) {
      return email.split('@').first;
    }
    return 'Athlete';
  }

  String get _initials {
    final parts = _displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) {
      return 'A';
    }
    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Level line under the name, from real gamification data when present.
  String get _levelLine {
    final level = _gamificationLevel;
    if (level == null) {
      return 'Fitness Enthusiast';
    }
    final tier = _gamificationTier;
    return tier == null || tier.isEmpty
        ? 'Level $level • Athlete'
        : 'Level $level • $tier Tier';
  }

  /// The gear icon scrolls to ACCOUNT SETTINGS.
  void _scrollToSettings() {
    final ctx = _settingsKey.currentContext;
    if (ctx == null) {
      return;
    }
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
      alignment: 0,
    );
  }

  /// Confirmation dialog before signing out.
  Future<void> _confirmLogout() async {
    final c = context.cf;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CF.rCard),
          side: BorderSide(color: c.border),
        ),
        title: Text(
          'LOGOUT ACCOUNT?',
          style: CFType.display(22, color: c.text),
        ),
        content: Text(
          'You will need to sign in again to access your tracked meals, '
          'water and weight history.',
          style: CFType.body(14, color: c.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'CANCEL',
              style: CFType.label(color: c.textMuted, size: 12),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: CF.error,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'LOGOUT',
              style: CFType.label(
                color: Colors.white,
                size: 12,
                weight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    context.read<AuthBloc>().add(SignOutRequested());
  }

  void _showThemeSheet(BuildContext context) {
    final c = context.cf;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetContext) {
        final currentMode = AppThemeController.instance.themeMode;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CFSheetHandle(),
                const CFLabel('APPEARANCE'),
                const SizedBox(height: 4),
                Text(
                  'CHOOSE THEME',
                  style: CFType.display(24, color: c.text),
                ),
                const SizedBox(height: 4),
                Text(
                  'Select how Calfit AI looks on your device.',
                  style: CFType.body(13, color: c.textMuted),
                ),
                const SizedBox(height: 18),
                _themeOptionTile(
                  c: c,
                  title: 'Dark Mode',
                  subtitle: 'High-contrast OLED athletic interface',
                  icon: Icons.dark_mode_rounded,
                  selected: currentMode == ThemeMode.dark,
                  onTap: () {
                    AppThemeController.instance.setThemeMode(ThemeMode.dark);
                    Navigator.pop(sheetContext);
                    setState(() {});
                  },
                ),
                const SizedBox(height: 10),
                _themeOptionTile(
                  c: c,
                  title: 'Light Mode',
                  subtitle: 'Crisp chalk-white daylight interface',
                  icon: Icons.light_mode_rounded,
                  selected: currentMode == ThemeMode.light,
                  onTap: () {
                    AppThemeController.instance.setThemeMode(ThemeMode.light);
                    Navigator.pop(sheetContext);
                    setState(() {});
                  },
                ),
                const SizedBox(height: 10),
                _themeOptionTile(
                  c: c,
                  title: 'System Default',
                  subtitle: 'Automatically matches your device settings',
                  icon: Icons.brightness_auto_rounded,
                  selected: currentMode == ThemeMode.system,
                  onTap: () {
                    AppThemeController.instance.setThemeMode(ThemeMode.system);
                    Navigator.pop(sheetContext);
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _themeOptionTile({
    required CFPalette c,
    required String title,
    required String subtitle,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) =>
      CFPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? c.surfaceAlt : c.bg,
            borderRadius: BorderRadius.circular(CF.rTile),
            border: Border.all(
              color: selected ? CF.volt : c.border,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              CFIconBadge(
                icon: icon,
                color: selected ? CF.volt : c.textMuted,
                size: 40,
                solid: selected,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: CFType.title(15, color: c.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: CFType.body(12, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: CF.volt,
                  size: 22,
                ),
            ],
          ),
        ),
      );

  /// Tap avatar -> pick a photo, upload to storage, save the URL to the
  /// profile and refresh immediately.
  Future<void> _changeAvatar() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) {
        return;
      }

      setState(() => _changingPhoto = true);
      final bytes = await picked.readAsBytes();

      final url = await AvatarUploader.upload(
        userId: user.id,
        bytes: bytes,
      );

      await sl<UserRepository>().updateUserProfile(
        user.id,
        {'avatar_url': url},
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _avatarUrl = url;
        _changingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Profile photo updated',
            style: CFType.body(13, color: CF.onVolt, weight: FontWeight.w700),
          ),
          backgroundColor: CF.volt,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Object catch (e) {
      debugPrint('Profile avatar change error: $e');
      debugPrint('Profile avatar change error type: ${e.runtimeType}');
      if (e is StorageException) {
        debugPrint('Profile avatar StorageException status=${e.statusCode} '
            'msg=${e.message}');
      }
      if (!mounted) {
        return;
      }
      setState(() => _changingPhoto = false);
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: e,
        customMessage: AppErrorFormatter.isNetworkError(e)
            ? AppErrorFormatter.noInternetMessage
            : 'Could not update photo. Please try again.',
      );
    }
  }

  void _listenToAuthState() {
    final authBloc = context.read<AuthBloc>();
    authBloc.stream.listen((state) {
      if (state is Unauthenticated && mounted) {
        context.go(AppRoutes.splash);
      }
    });
  }

  void _onExternalRefresh() {
    if (!mounted) {
      return;
    }
    _loadWeightMetric();
    _loadTodayGoals();
  }

  @override
  void dispose() {
    HomeDataRefreshNotifier.instance.removeListener(_onExternalRefresh);
    super.dispose();
  }

  static double _goalProgress(int consumed, int target) {
    if (target <= 0) {
      return 0;
    }
    return (consumed / target).clamp(0.0, 1.0);
  }

  static int _goalPercent(int consumed, int target) {
    if (target <= 0) {
      return 0;
    }
    return ((consumed / target) * 100).round().clamp(0, 999);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final overall = _goalPercent(_calorieConsumed, _calorieGoal);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(CF.pagePad, 12, CF.pagePad, 132),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Top Bar ──
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const CFLabel('ACCOUNT & PREFERENCES'),
                        const SizedBox(height: 2),
                        Text(
                          'PROFILE',
                          style: CFType.display(30, color: c.text),
                        ),
                      ],
                    ),
                  ),
                  CFIconButton(
                    icon: c.isDark
                        ? Icons.light_mode_rounded
                        : Icons.dark_mode_rounded,
                    size: 42,
                    onTap: () {
                      AppThemeController.instance.toggleTheme();
                      setState(() {});
                    },
                  ),
                  const SizedBox(width: 8),
                  CFIconButton(
                    icon: Icons.workspace_premium_rounded,
                    size: 42,
                    iconColor: _isPremium ? CF.xp : c.text,
                    onTap: () => context.push(AppRoutes.subscription),
                  ),
                  const SizedBox(width: 8),
                  CFIconButton(
                    icon: Icons.tune_rounded,
                    size: 42,
                    onTap: _scrollToSettings,
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // ── Athlete Card Header ──
              _buildAthleteCard(c, overall),
              const SizedBox(height: 24),

              // ── Today's Goals ──
              _buildTodayGoalsCard(c, overall),
              const SizedBox(height: 24),

              // ── Achievements ──
              CFSectionHeader(
                'ACHIEVEMENTS',
                action: 'View All',
                onAction: () => context.push(AppRoutes.achievements),
              ),
              Row(
                children: [
                  Expanded(
                    child: _AchievementTile(
                      icon: Icons.bolt_rounded,
                      color: CF.volt,
                      label: 'Early Riser',
                      subtitle: 'Streak',
                      onTap: () => context.push(AppRoutes.achievements),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AchievementTile(
                      icon: Icons.water_drop_rounded,
                      color: CF.water,
                      label: 'H2O Master',
                      subtitle: 'Hydration',
                      onTap: () => context.push(AppRoutes.achievements),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _AchievementTile(
                      icon: Icons.center_focus_strong_rounded,
                      color: CF.protein,
                      label: 'Macro King',
                      subtitle: 'Nutrition',
                      onTap: () => context.push(AppRoutes.achievements),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),

              // ── Account Settings ──
              CFSectionHeader(
                'ACCOUNT SETTINGS',
                key: _settingsKey,
              ),

              // Theme Mode Selector Card
              _buildThemeSelectorCard(c),
              const SizedBox(height: CF.gap),

              // Grouped Settings Card
              CFCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    CFListRow(
                      icon: Icons.person_rounded,
                      iconColor: c.accentText,
                      title: 'Personal Information',
                      subtitle: 'Profile, metrics & photo',
                      onTap: () async {
                        final updated =
                            await context.push<dynamic>(AppRoutes.personalInfo);
                        if (!mounted) {
                          return;
                        }
                        if (updated is UserProfileModel) {
                          setState(() {
                            _profileName = updated.name;
                            _avatarUrl = updated.avatarUrl ?? _avatarUrl;
                            if (updated.targetCalories > 0) {
                              _calorieGoal = updated.targetCalories;
                            }
                            if (updated.targetProtein > 0) {
                              _proteinGoal = updated.targetProtein;
                            }
                            if (updated.dailyWaterMl > 0) {
                              _waterGoalMl = updated.dailyWaterMl;
                            }
                          });
                        }
                        await _loadTodayGoals();
                      },
                    ),
                    Divider(height: 1, color: c.borderSubtle),
                    CFListRow(
                      icon: Icons.track_changes_rounded,
                      iconColor: CF.success,
                      title: 'Health Goals',
                      subtitle: _goalTypeTitle ?? 'Not set',
                      onTap: () => context.push(AppRoutes.healthGoals),
                    ),
                    Divider(height: 1, color: c.borderSubtle),
                    CFListRow(
                      icon: Icons.workspace_premium_rounded,
                      iconColor: CF.xp,
                      title: 'Premium Subscription',
                      subtitle: _isPremium
                          ? 'All Pro features unlocked'
                          : 'Unlock AI coaching & analytics',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CFTag(
                            _isPremium ? 'ACTIVE' : 'UPGRADE',
                            color: _isPremium ? CF.volt : c.surfaceAlt,
                            textColor: _isPremium ? CF.onVolt : c.accentText,
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.chevron_right_rounded, color: c.textFaint),
                        ],
                      ),
                      onTap: () => context.push(AppRoutes.subscription),
                    ),
                    Divider(height: 1, color: c.borderSubtle),
                    CFListRow(
                      icon: Icons.notifications_rounded,
                      iconColor: CF.protein,
                      title: 'Notifications',
                      subtitle: 'Daily reminders',
                      onTap: () => context.push(AppRoutes.notifications),
                    ),
                    Divider(height: 1, color: c.borderSubtle),
                    CFListRow(
                      icon: Icons.monitor_weight_rounded,
                      iconColor: CF.water,
                      title: 'BMI Calculator',
                      subtitle: 'Quick body mass check',
                      onTap: () => context.push(AppRoutes.bmi),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: CF.gap),

              // Destructive Account Action Card
              CFCard(
                padding: EdgeInsets.zero,
                borderColor: CF.error.withValues(alpha: 0.35),
                child: CFListRow(
                  icon: Icons.logout_rounded,
                  title: 'Logout Account',
                  subtitle: 'Sign out of Calfit AI on this device',
                  destructive: true,
                  onTap: _confirmLogout,
                ),
              ),
              const SizedBox(height: 22),

              // ── Footer ──
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CFLogo(size: 18, showWordmark: false),
                    const SizedBox(width: 8),
                    Text(
                      'Calfit AI v2.4.0 • Built for Athletes',
                      style: CFType.body(12, color: c.textFaint),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAthleteCard(CFPalette c, int overallPercent) => CFCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                // Avatar with CF.volt ring
                CFPressable(
                  onTap: _changingPhoto ? () {} : _changeAvatar,
                  child: SizedBox(
                    width: 80,
                    height: 80,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: CF.volt, width: 2.5),
                          ),
                          child: ClipOval(
                            child: Container(
                              color: c.surfaceAlt,
                              child: _avatarUrl != null &&
                                      _avatarUrl!.isNotEmpty
                                  ? Image.network(
                                      _avatarUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) =>
                                          _avatarInitials(c),
                                    )
                                  : _avatarInitials(c),
                            ),
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: CF.volt,
                              border: Border.all(color: c.surface, width: 2),
                            ),
                            child: _changingPhoto
                                ? const Padding(
                                    padding: EdgeInsets.all(6),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: CF.onVolt,
                                    ),
                                  )
                                : const Icon(
                                    Icons.camera_alt_rounded,
                                    size: 14,
                                    color: CF.onVolt,
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 16),

                // Athlete identity & membership
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _displayName.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CFType.display(26, color: c.text),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _levelLine,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CFType.body(12.5, color: c.textMuted),
                      ),
                      const SizedBox(height: 10),
                      CFPressable(
                        onTap: () => context.push(AppRoutes.subscription),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: _isPremium ? CF.volt : c.surfaceAlt,
                            borderRadius: BorderRadius.circular(CF.rPill),
                            border: _isPremium
                                ? null
                                : Border.all(color: c.border),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _isPremium
                                    ? Icons.workspace_premium_rounded
                                    : Icons.bolt_rounded,
                                size: 14,
                                color: _isPremium ? CF.onVolt : c.accentText,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _isPremium
                                    ? 'PRO MEMBER'
                                    : 'FREE PLAN • UPGRADE',
                                style: CFType.label(
                                  color: _isPremium ? CF.onVolt : c.text,
                                  size: 10,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Divider(height: 1, color: c.borderSubtle),
            const SizedBox(height: 16),

            // Compact Athlete Stat Strip
            Row(
              children: [
                Expanded(
                  child: _statCell(
                    c,
                    value: '$_streak',
                    unit: 'd',
                    label: 'STREAK',
                    valueColor: _streakTodayActive ? CF.streak : c.text,
                    dotColor: _streakTodayActive ? CF.success : null,
                  ),
                ),
                Container(width: 1, height: 34, color: c.borderSubtle),
                Expanded(
                  child: _statCell(
                    c,
                    value: _weightValue,
                    unit: 'kg',
                    label: _weightLabel,
                    valueColor: c.text,
                  ),
                ),
                Container(width: 1, height: 34, color: c.borderSubtle),
                Expanded(
                  child: _statCell(
                    c,
                    value: '$overallPercent',
                    unit: '%',
                    label: 'TODAY',
                    valueColor: c.accentText,
                  ),
                ),
              ],
            ),
            if (_weightSubtitle.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _streakTodayActive
                        ? Icons.local_fire_department_rounded
                        : Icons.info_outline_rounded,
                    size: 13,
                    color: _streakTodayActive ? CF.streak : c.textFaint,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      _streakTodayActive
                          ? 'Streak active today • $_weightSubtitle'
                          : 'Log a meal today • $_weightSubtitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CFType.body(11.5, color: c.textMuted),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );

  Widget _avatarInitials(CFPalette c) => Center(
        child: Text(
          _initials,
          style: CFType.display(28, color: c.accentText),
        ),
      );

  Widget _statCell(
    CFPalette c, {
    required String value,
    required String unit,
    required String label,
    required Color valueColor,
    Color? dotColor,
  }) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: CFType.number(28, color: valueColor)),
              const SizedBox(width: 2),
              Text(
                unit,
                style: CFType.title(
                  12,
                  color: c.textMuted,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.label(color: c.textMuted, size: 9.5),
                ),
              ),
            ],
          ),
        ],
      );

  Widget _buildTodayGoalsCard(CFPalette c, int overall) => CFCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const CFLabel('DAILY PROGRESS'),
                      const SizedBox(height: 2),
                      Text(
                        "TODAY'S GOALS",
                        style: CFType.display(22, color: c.text),
                      ),
                    ],
                  ),
                ),
                CFTag('$overall% DONE'),
              ],
            ),
            const SizedBox(height: 16),
            _GoalProgressRow(
              icon: Icons.local_fire_department_rounded,
              color: CF.volt,
              label: 'Calories',
              value: '$_calorieConsumed / $_calorieGoal kcal',
              progress: _goalProgress(_calorieConsumed, _calorieGoal),
              onTap: () => context.push(AppRoutes.mealTracking),
            ),
            const SizedBox(height: 14),
            _GoalProgressRow(
              icon: Icons.water_drop_rounded,
              color: CF.water,
              label: 'Water Intake',
              value: '$_waterConsumedMl / $_waterGoalMl ml',
              progress: _goalProgress(_waterConsumedMl, _waterGoalMl),
              onTap: () => context.push(AppRoutes.waterTracker),
            ),
            const SizedBox(height: 14),
            _GoalProgressRow(
              icon: Icons.fitness_center_rounded,
              color: CF.protein,
              label: 'Protein',
              value:
                  '${_proteinConsumed.toStringAsFixed(0)} / ${_proteinGoal.toStringAsFixed(0)} g',
              progress: _goalProgress(
                _proteinConsumed.toInt(),
                _proteinGoal.toInt(),
              ),
              onTap: () => context.push(AppRoutes.mealTracking),
            ),
          ],
        ),
      );

  Widget _buildThemeSelectorCard(CFPalette c) {
    final currentMode = AppThemeController.instance.themeMode;
    return CFCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CFPressable(
            onTap: () => _showThemeSheet(context),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.palette_rounded,
                    size: 19,
                    color: c.accentText,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'App Appearance',
                        style: CFType.title(
                          15,
                          color: c.text,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppThemeController.instance.themeModeLabel,
                        style: CFType.body(12, color: c.textMuted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.textFaint),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.borderSubtle),
            ),
            child: Row(
              children: [
                _themeSegment(
                  c,
                  label: 'SYSTEM',
                  icon: Icons.brightness_auto_rounded,
                  selected: currentMode == ThemeMode.system,
                  onTap: () {
                    AppThemeController.instance.setThemeMode(ThemeMode.system);
                    setState(() {});
                  },
                ),
                _themeSegment(
                  c,
                  label: 'LIGHT',
                  icon: Icons.light_mode_rounded,
                  selected: currentMode == ThemeMode.light,
                  onTap: () {
                    AppThemeController.instance.setThemeMode(ThemeMode.light);
                    setState(() {});
                  },
                ),
                _themeSegment(
                  c,
                  label: 'DARK',
                  icon: Icons.dark_mode_rounded,
                  selected: currentMode == ThemeMode.dark,
                  onTap: () {
                    AppThemeController.instance.setThemeMode(ThemeMode.dark);
                    setState(() {});
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeSegment(
    CFPalette c, {
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) =>
      Expanded(
        child: CFPressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? CF.volt : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 15,
                  color: selected ? CF.onVolt : c.textMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: CFType.label(
                    color: selected ? CF.onVolt : c.textMuted,
                    size: 10.5,
                    weight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _AchievementTile extends StatelessWidget {
  const _AchievementTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          CFIconBadge(icon: icon, color: color, size: 46),
          const SizedBox(height: 10),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: CFType.title(12.5, color: c.text),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: CFType.body(11, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

class _GoalProgressRow extends StatelessWidget {
  const _GoalProgressRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.progress,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: Column(
        children: [
          Row(
            children: [
              CFIconBadge(icon: icon, color: color, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: CFType.title(14, color: c.text),
                ),
              ),
              Text(
                value,
                style: CFType.body(
                  12.5,
                  color: c.textMuted,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 16, color: c.textFaint),
            ],
          ),
          const SizedBox(height: 8),
          CFBar(value: progress, color: color, height: 7),
        ],
      ),
    );
  }
}
