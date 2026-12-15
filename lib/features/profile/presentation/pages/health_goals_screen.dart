import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/entities/goal_entity.dart';
import '../../../../core/domain/entities/user_profile_entity.dart';
import '../../../../core/domain/repositories/user_repository.dart';
import '../../../../core/services/home_data_cache.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../../../shared/widgets/network_error_widget.dart';

class _GoalOption {
  const _GoalOption({
    required this.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
}

const _goalOptions = <_GoalOption>[
  _GoalOption(
    key: 'weight_loss',
    title: 'Weight Loss',
    subtitle: 'Calorie deficit',
    icon: Icons.local_fire_department_rounded,
    accent: CF.burn,
  ),
  _GoalOption(
    key: 'muscle_gain',
    title: 'Muscle Gain',
    subtitle: 'High protein build',
    icon: Icons.fitness_center_rounded,
    accent: CF.volt,
  ),
  _GoalOption(
    key: 'maintenance',
    title: 'Maintain',
    subtitle: 'Stay balanced',
    icon: Icons.balance_rounded,
    accent: CF.water,
  ),
  _GoalOption(
    key: 'weight_gain',
    title: 'Healthy Gain',
    subtitle: 'Steady surplus',
    icon: Icons.trending_up_rounded,
    accent: CF.success,
  ),
];

/// Full-screen summary & editor for the user's health & nutrition goals,
/// loaded live from the `goals` and `user_profiles` tables.
class HealthGoalsScreen extends StatefulWidget {
  const HealthGoalsScreen({super.key});

  @override
  State<HealthGoalsScreen> createState() => _HealthGoalsScreenState();
}

class _HealthGoalsScreenState extends State<HealthGoalsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _caloriesCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatCtrl = TextEditingController();

  GoalEntity? _goals;
  UserProfileEntity? _profile;
  String _selectedGoalType = 'maintenance';
  bool _loading = true;
  bool _saving = false;
  dynamic _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatCtrl.dispose();
    super.dispose();
  }

  void _populateFields(GoalEntity? goals, UserProfileEntity? profile) {
    final resolvedGoal = goals?.goalType ?? profile?.goalType;
    if (resolvedGoal != null && resolvedGoal.isNotEmpty) {
      _selectedGoalType = resolvedGoal;
    }
    final cal = goals?.targetCalories ?? 0;
    final protein = goals?.targetProtein ?? 0;
    final carbs = goals?.targetCarbs ?? 0;
    final fat = goals?.targetFat ?? 0;
    _caloriesCtrl.text = cal > 0 ? cal.toString() : '';
    _proteinCtrl.text = protein > 0 ? _fmtInputNum(protein) : '';
    _carbsCtrl.text = carbs > 0 ? _fmtInputNum(carbs) : '';
    _fatCtrl.text = fat > 0 ? _fmtInputNum(fat) : '';
  }

  Future<void> _load() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() => _loading = false);
      }
      return;
    }
    try {
      final repo = sl<UserRepository>();
      final goals = await repo.getUserGoals(user.id);
      final profile = await repo.getUserProfile(user.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _goals = goals;
        _profile = profile;
        _populateFields(goals, profile);
        _loading = false;
        _error = null;
      });
    } on Object catch (e) {
      debugPrint('HealthGoals load error: $e');
      final cached = HomeDataCache.getCached(user.id);
      GoalEntity? fallbackGoals;
      if (cached != null && cached.targetCalories > 0) {
        fallbackGoals = GoalEntity(
          id: 'cached',
          userId: user.id,
          targetCalories: cached.targetCalories,
          targetProtein: cached.targetProtein,
          targetCarbs: cached.targetCarbs,
          targetFat: cached.targetFat,
          dailyWaterMl: cached.targetWaterMl,
        );
      }
      if (mounted) {
        setState(() {
          _goals ??= fallbackGoals;
          _populateFields(_goals, _profile);
          _error = e;
          _loading = false;
        });
      }
    }
  }

  Future<void> _saveGoals() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      return;
    }

    final calories = int.tryParse(_caloriesCtrl.text.trim()) ??
        (_goals?.targetCalories ?? 2000);
    final protein = double.tryParse(_proteinCtrl.text.trim()) ??
        (_goals?.targetProtein ?? 0);
    final carbs = double.tryParse(_carbsCtrl.text.trim()) ??
        (_goals?.targetCarbs ?? 0);
    final fat =
        double.tryParse(_fatCtrl.text.trim()) ?? (_goals?.targetFat ?? 0);

    setState(() => _saving = true);
    try {
      final repo = sl<UserRepository>();
      await repo.updateGoals(user.id, {
        'goal_type': _selectedGoalType,
        'target_calories': calories,
        'target_protein': protein,
        'target_carbs': carbs,
        'target_fat': fat,
      });
      await repo.updateUserProfile(user.id, {
        'goal_type': _selectedGoalType,
      });

      HomeDataRefreshNotifier.instance.refresh();

      if (!mounted) {
        return;
      }
      setState(() {
        _goals = (_goals ?? GoalEntity(id: '', userId: user.id)).copyWith(
          goalType: _selectedGoalType,
          targetCalories: calories,
          targetProtein: protein,
          targetCarbs: carbs,
          targetFat: fat,
        );
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Daily targets updated',
            style: CFType.body(13, color: CF.onVolt, weight: FontWeight.w700),
          ),
          backgroundColor: CF.volt,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Object catch (e) {
      debugPrint('HealthGoals save error: $e');
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: e,
        customMessage: AppErrorFormatter.isNetworkError(e)
            ? AppErrorFormatter.noInternetMessage
            : 'Could not save goals. Please try again.',
      );
    }
  }

  String _titleCase(String? s) {
    if (s == null || s.isEmpty) {
      return '-';
    }
    return s.split('_').map((w) {
      if (w.isEmpty) {
        return w;
      }
      return w[0].toUpperCase() + w.substring(1);
    }).join(' ');
  }

  String _fmtNum(double? v) => v == null
      ? '-'
      : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());

  String _fmtInputNum(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  String _fmtDate(DateTime d) {
    const months = [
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
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final hasData = _goals != null || _profile != null;

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const CFScreenHeader(
              title: 'HEALTH GOALS',
              subtitle: 'DAILY TARGETS',
            ),
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(color: c.accentText),
                    )
                  : !hasData
                      ? NetworkErrorWidget(
                          error: _error,
                          onRetry: () {
                            setState(() {
                              _loading = true;
                              _error = null;
                            });
                            _load();
                          },
                        )
                      : _buildContent(c),
            ),
          ],
        ),
      ),
      bottomNavigationBar: !hasData || _loading
          ? null
          : Container(
              decoration: BoxDecoration(
                color: c.bg,
                border: Border(top: BorderSide(color: c.borderSubtle)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    CF.pagePad,
                    12,
                    CF.pagePad,
                    12,
                  ),
                  child: CFButton(
                    label: 'SAVE TARGETS',
                    icon: Icons.check_rounded,
                    loading: _saving,
                    onPressed: _saving ? null : _saveGoals,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildContent(CFPalette c) {
    final g = _goals;
    final p = _profile;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(CF.pagePad, 8, CF.pagePad, 28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null && AppErrorFormatter.isNetworkError(_error)) ...[
              NetworkErrorWidget(
                error: _error,
                compact: true,
                onRetry: _load,
                message: 'Showing cached goals. Tap to sync.',
              ),
              const SizedBox(height: 14),
            ],

            // ── Selectable Primary Goal Cards ──
            CFSectionHeader(
              'PRIMARY GOAL',
              action: g?.targetDate != null
                  ? 'Target ${_fmtDate(g!.targetDate!)}'
                  : null,
            ),
            _buildGoalGrid(c),
            const SizedBox(height: 24),

            // ── Daily Calorie & Macro Target Inputs ──
            const CFSectionHeader('DAILY TARGETS'),
            _buildCalorieInputCard(c),
            const SizedBox(height: CF.gap),
            Row(
              children: [
                Expanded(
                  child: _buildMacroInputCard(
                    c,
                    label: 'PROTEIN',
                    unit: 'g',
                    color: CF.protein,
                    controller: _proteinCtrl,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMacroInputCard(
                    c,
                    label: 'CARBS',
                    unit: 'g',
                    color: CF.carbs,
                    controller: _carbsCtrl,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMacroInputCard(
                    c,
                    label: 'FAT',
                    unit: 'g',
                    color: CF.fat,
                    controller: _fatCtrl,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // ── Body & Lifestyle Summary ──
            const CFSectionHeader('BODY & LIFESTYLE'),
            CFCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _metricRow(
                    c,
                    Icons.height_rounded,
                    'Height',
                    p?.heightCm != null ? '${_fmtNum(p!.heightCm)} cm' : '-',
                  ),
                  Divider(height: 1, color: c.borderSubtle),
                  _metricRow(
                    c,
                    Icons.scale_rounded,
                    'Current Weight',
                    p?.currentWeightKg != null
                        ? '${_fmtNum(p!.currentWeightKg)} kg'
                        : p?.weightKg != null
                            ? '${_fmtNum(p!.weightKg)} kg'
                            : '-',
                  ),
                  Divider(height: 1, color: c.borderSubtle),
                  _metricRow(
                    c,
                    Icons.speed_rounded,
                    'Activity Level',
                    _titleCase(p?.activityLevel),
                  ),
                  Divider(height: 1, color: c.borderSubtle),
                  _metricRow(
                    c,
                    Icons.fitness_center_rounded,
                    'Goal Type',
                    _titleCase(_selectedGoalType),
                  ),
                  Divider(height: 1, color: c.borderSubtle),
                  _metricRow(
                    c,
                    Icons.bolt_rounded,
                    'Weekly Pace',
                    g?.weeklyPaceKg != null
                        ? '${_fmtNum(g!.weeklyPaceKg)} kg/wk'
                        : '-',
                  ),
                  if ((g?.dailyWaterMl ?? 0) > 0) ...[
                    Divider(height: 1, color: c.borderSubtle),
                    _metricRow(
                      c,
                      Icons.water_drop_rounded,
                      'Daily Water',
                      '${g!.dailyWaterMl} ml',
                      iconColor: CF.water,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGoalGrid(CFPalette c) => GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _goalOptions.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 1.52,
        ),
        itemBuilder: (context, index) {
          final opt = _goalOptions[index];
          final selected = _selectedGoalType == opt.key;
          return CFPressable(
            onTap: () => setState(() => _selectedGoalType = opt.key),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: selected ? c.surfaceAlt : c.surface,
                borderRadius: BorderRadius.circular(CF.rCard),
                border: Border.all(
                  color: selected ? CF.volt : c.border,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CFIconBadge(
                        icon: opt.icon,
                        color: selected ? CF.volt : opt.accent,
                        size: 36,
                        solid: selected,
                      ),
                      if (selected)
                        Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(
                            color: CF.volt,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: CF.onVolt,
                          ),
                        ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opt.title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CFType.display(17, color: c.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        opt.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CFType.body(11.5, color: c.textMuted),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );

  Widget _buildCalorieInputCard(CFPalette c) => CFCard(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const CFIconBadge(
              icon: Icons.local_fire_department_rounded,
              color: CF.volt,
              size: 48,
              solid: true,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CFLabel('DAILY CALORIES'),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _caloriesCtrl,
                          keyboardType: TextInputType.number,
                          cursorColor: CF.volt,
                          style: CFType.number(40, color: c.text),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: '2000',
                            hintStyle: CFType.number(40, color: c.textFaint),
                            contentPadding: EdgeInsets.zero,
                            border: InputBorder.none,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'Required';
                            }
                            final parsed = int.tryParse(v.trim());
                            if (parsed == null || parsed <= 0) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'KCAL',
                        style: CFType.label(
                          color: c.accentText,
                          size: 12,
                          weight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _buildMacroInputCard(
    CFPalette c, {
    required String label,
    required String unit,
    required Color color,
    required TextEditingController controller,
  }) =>
      CFCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: CFLabel(label, size: 10),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: controller,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    cursorColor: CF.volt,
                    style: CFType.number(30, color: c.text),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: '0',
                      hintStyle: CFType.number(30, color: c.textFaint),
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                    ),
                    validator: (v) {
                      if (v != null &&
                          v.trim().isNotEmpty &&
                          double.tryParse(v.trim()) == null) {
                        return 'Invalid';
                      }
                      return null;
                    },
                  ),
                ),
                Text(
                  unit,
                  style: CFType.title(
                    13,
                    color: c.textMuted,
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _metricRow(
    CFPalette c,
    IconData icon,
    String label,
    String value, {
    Color? iconColor,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                color: iconColor ?? c.accentText,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: CFType.body(
                  14,
                  color: c.textMuted,
                  weight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              value,
              style: CFType.title(14, color: c.text),
            ),
          ],
        ),
      );
}
