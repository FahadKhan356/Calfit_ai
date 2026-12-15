import 'package:fitfuel_ai/core/di/service_locator.dart';
import 'package:fitfuel_ai/core/domain/usecases/all_usecases.dart';
import 'package:fitfuel_ai/core/services/home_data_refresh_notifier.dart';
import 'package:fitfuel_ai/core/theme/cf_tokens.dart';
import 'package:fitfuel_ai/core/utils/app_error_formatter.dart';
import 'package:fitfuel_ai/core/utils/bmi_calculator.dart';
import 'package:fitfuel_ai/shared/widgets/cf_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum _UnitSystem { metric, imperial }

class BmiScreen extends StatefulWidget {
  const BmiScreen({super.key});

  @override
  State<BmiScreen> createState() => _BmiScreenState();
}

class _BmiScreenState extends State<BmiScreen> {
  _UnitSystem _unitSystem = _UnitSystem.metric;
  bool _isMale = true;
  int _age = 25;

  // Stored in canonical metric values internally
  double _weightKg = 72;
  double _heightCm = 175;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadProfileValues();
  }

  Future<void> _loadProfileValues() async {
    try {
      final userId = Supabase.instance.client.auth.currentUser?.id;
      if (userId == null) {
        return;
      }
      final profile = await sl<LoadUserProfileUseCase>().call(userId);
      if (profile == null || !mounted) {
        return;
      }

      setState(() {
        final effectiveWeight = profile.currentWeightKg ?? profile.weightKg;
        if (effectiveWeight != null && effectiveWeight > 0) {
          _weightKg = effectiveWeight;
        }
        if (profile.heightCm != null && profile.heightCm! > 0) {
          _heightCm = profile.heightCm!;
        }
        if (profile.gender != null) {
          _isMale = profile.gender!.toLowerCase() != 'female';
        }
        if (profile.age != null && profile.age! > 0) {
          _age = profile.age!;
        }
      });
    } on Object catch (_) {
      // Fallback to defaults
    }
  }

  Future<void> _saveWeightToProfile() async {
    await HapticFeedback.mediumImpact();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId == null) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to save your weight.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final bmiResult = BmiCalculator.calculate(
        weightKg: _weightKg,
        heightCm: _heightCm,
        age: _age,
        isMale: _isMale,
      );

      // 1. Log weight entry
      await sl<TrackWeightUseCase>().call(
        userId,
        DateTime.now(),
        _weightKg,
        _heightCm,
        bmiResult.estimatedBodyFatPercentage,
        'Logged via BMI Calculator',
      );

      // 2. Update user profile
      try {
        await sl<UpdateUserProfileUseCase>().call(userId, {
          'weight_kg': _weightKg,
          'height_cm': _heightCm,
          'age': _age,
          'gender': _isMale ? 'male' : 'female',
        });
      } on Object catch (e) {
        debugPrint('UpdateUserProfileUseCase non-fatal error: $e');
      }

      HomeDataRefreshNotifier.instance.refresh();

      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Weight $_displayWeightText successfully logged to your profile!',
          ),
          backgroundColor: CF.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Object catch (e) {
      if (!mounted) {
        return;
      }
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: e,
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  String get _displayWeightText => _unitSystem == _UnitSystem.metric
      ? '${_weightKg.toStringAsFixed(1)} kg'
      : '${BmiCalculator.kgToLbs(_weightKg).toStringAsFixed(1)} lbs';

  Color _categoryColor(BmiCategory category) => switch (category) {
        BmiCategory.severeUnderweight ||
        BmiCategory.moderateUnderweight ||
        BmiCategory.mildUnderweight =>
          CF.fat,
        BmiCategory.normal => CF.success,
        BmiCategory.overweight => CF.warning,
        BmiCategory.obeseClassI ||
        BmiCategory.obeseClassII ||
        BmiCategory.obeseClassIII =>
          CF.error,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final result = BmiCalculator.calculate(
      weightKg: _weightKg,
      heightCm: _heightCm,
      age: _age,
      isMale: _isMale,
    );
    final catColor = _categoryColor(result.category);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            CFScreenHeader(
              title: 'BMI',
              subtitle: 'BODY MASS INDEX',
              actions: [
                _buildUnitSegmentedToggle(c),
              ],
            ),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  CF.pagePad,
                  4,
                  CF.pagePad,
                  32,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeroBmiCard(c, result, catColor),
                    const SizedBox(height: 14),
                    _buildGaugeSpectrumCard(c, result, catColor),
                    const SizedBox(height: 14),
                    _buildBodyCompositionRow(c, result),
                    const SizedBox(height: 20),
                    const CFSectionHeader('BODY METRICS'),
                    _buildInputControls(c),
                    const SizedBox(height: 20),
                    const CFSectionHeader('WHO CATEGORIES'),
                    _buildCategoriesBreakdown(c, result.category),
                    const SizedBox(height: 14),
                    _buildActionAdviceCard(c, result),
                    const SizedBox(height: 22),
                    CFButton(
                      label: 'SAVE & LOG WEIGHT',
                      icon: Icons.bookmark_add_rounded,
                      loading: _isSaving,
                      onPressed: _isSaving ? null : _saveWeightToProfile,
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

  Widget _buildUnitSegmentedToggle(CFPalette c) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(CF.rPill),
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _unitPill(c, 'METRIC', _unitSystem == _UnitSystem.metric, () {
              HapticFeedback.selectionClick();
              setState(() => _unitSystem = _UnitSystem.metric);
            }),
            _unitPill(c, 'IMP', _unitSystem == _UnitSystem.imperial, () {
              HapticFeedback.selectionClick();
              setState(() => _unitSystem = _UnitSystem.imperial);
            }),
          ],
        ),
      );

  Widget _unitPill(
    CFPalette c,
    String text,
    bool active,
    VoidCallback onTap,
  ) =>
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: active ? CF.volt : Colors.transparent,
            borderRadius: BorderRadius.circular(CF.rPill),
          ),
          child: Text(
            text,
            style: CFType.label(
              color: active ? CF.onVolt : c.textMuted,
              size: 10,
              weight: FontWeight.w800,
            ),
          ),
        ),
      );

  Widget _buildHeroBmiCard(CFPalette c, BmiResult result, Color catColor) {
    final healthyRange = _unitSystem == _UnitSystem.metric
        ? '${result.healthyWeightMinKg.toStringAsFixed(0)} – ${result.healthyWeightMaxKg.toStringAsFixed(0)} kg'
        : '${BmiCalculator.kgToLbs(result.healthyWeightMinKg).toStringAsFixed(0)} – ${BmiCalculator.kgToLbs(result.healthyWeightMaxKg).toStringAsFixed(0)} lbs';

    final deltaVal = _unitSystem == _UnitSystem.metric
        ? result.deltaToHealthyKg.abs().toStringAsFixed(1)
        : BmiCalculator.kgToLbs(result.deltaToHealthyKg.abs())
            .toStringAsFixed(1);
    final unit = _unitSystem == _UnitSystem.metric ? 'kg' : 'lbs';

    final deltaText = result.deltaToHealthyKg == 0
        ? 'Healthy weight maintained'
        : result.deltaToHealthyKg < 0
            ? 'Gain $deltaVal $unit to reach healthy band'
            : 'Lose $deltaVal $unit to reach healthy band';

    return CFCard(
      padding: const EdgeInsets.all(20),
      borderColor: catColor.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CFLabel('YOUR BODY MASS INDEX'),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          result.bmi.toStringAsFixed(1),
                          style: CFType.number(64, color: catColor),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'BMI',
                          style: CFType.title(15, color: c.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              CFTag(
                result.category.diagnostic,
                color: catColor.withValues(alpha: 0.16),
                textColor: catColor,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(CF.rTile),
              border: Border.all(color: c.border),
            ),
            child: Row(
              children: [
                Icon(
                  result.deltaToHealthyKg == 0
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
                  size: 18,
                  color: catColor,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        deltaText,
                        style: CFType.title(13, color: c.text),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Normal WHO Band: $healthyRange',
                        style: CFType.body(11.5, color: c.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGaugeSpectrumCard(
    CFPalette c,
    BmiResult result,
    Color catColor,
  ) {
    final clampedBmi = result.bmi.clamp(14.0, 38.0);
    final indicatorRatio = ((clampedBmi - 14.0) / (38.0 - 14.0)).clamp(0.0, 1.0);

    return CFCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CFLabel('SPECTRUM SCALE'),
              const Spacer(),
              Text(
                'WHO Standard',
                style: CFType.body(11.5, color: c.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final pinPosition =
                  (indicatorRatio * width).clamp(18.0, width - 18.0);

              return Column(
                children: [
                  SizedBox(
                    height: 28,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOut,
                          left: pinPosition - 18,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 36,
                                height: 18,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: catColor,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  result.bmi.toStringAsFixed(1),
                                  style: CFType.number(
                                    13,
                                    color: CF.onVolt,
                                    weight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.arrow_drop_down_rounded,
                                size: 14,
                                color: catColor,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(CF.rPill),
                    child: SizedBox(
                      height: 12,
                      child: Row(
                        children: [
                          Expanded(
                            flex: 19,
                            child: Container(color: CF.fat),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            flex: 27,
                            child: Container(color: CF.success),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            flex: 21,
                            child: Container(color: CF.warning),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            flex: 33,
                            child: Container(color: CF.error),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _scaleLabel(c, '< 18.5', 'Under'),
                      _scaleLabel(c, '18.5–24.9', 'Normal'),
                      _scaleLabel(c, '25–29.9', 'Over'),
                      _scaleLabel(c, '≥ 30', 'Obese'),
                    ],
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _scaleLabel(CFPalette c, String range, String label) => Column(
        children: [
          Text(
            range,
            style: CFType.number(13, color: c.text),
          ),
          const SizedBox(height: 1),
          CFLabel(label, size: 9, color: c.textMuted),
        ],
      );

  Widget _buildBodyCompositionRow(CFPalette c, BmiResult result) => Row(
        children: [
          Expanded(
            child: _statTile(
              c: c,
              title: 'BODY FAT',
              value: result.estimatedBodyFatPercentage != null
                  ? '${result.estimatedBodyFatPercentage!.toStringAsFixed(1)}%'
                  : '—',
              subtitle: _isMale ? 'Male est.' : 'Female est.',
              icon: Icons.pie_chart_rounded,
              color: CF.weight,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statTile(
              c: c,
              title: 'DAILY BMR',
              value: result.bmrKcal != null ? '${result.bmrKcal!.round()}' : '—',
              subtitle: 'kcal / day',
              icon: Icons.local_fire_department_rounded,
              color: CF.burn,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statTile(
              c: c,
              title: 'BMI PRIME',
              value: result.bmiPrime.toStringAsFixed(2),
              subtitle: '1.0 = bound',
              icon: Icons.speed_rounded,
              color: CF.water,
            ),
          ),
        ],
      );

  Widget _statTile({
    required CFPalette c,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) =>
      CFCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        radius: CF.rTile,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: CFType.number(26, color: c.text),
              ),
            ),
            const SizedBox(height: 4),
            CFLabel(title, size: 9.5, color: c.textMuted),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: CFType.body(10.5, color: c.textFaint),
            ),
          ],
        ),
      );

  Widget _buildInputControls(CFPalette c) => CFCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Gender and Age row
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      _genderButton(
                        c,
                        'MALE',
                        Icons.male_rounded,
                        _isMale,
                        () => setState(() => _isMale = true),
                      ),
                      const SizedBox(width: 8),
                      _genderButton(
                        c,
                        'FEMALE',
                        Icons.female_rounded,
                        !_isMale,
                        () => setState(() => _isMale = false),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _stepperButton(c, Icons.remove_rounded, () {
                          if (_age > 10) {
                            setState(() => _age--);
                          }
                        }),
                        Text(
                          '$_age',
                          style: CFType.number(22, color: c.text),
                        ),
                        _stepperButton(c, Icons.add_rounded, () {
                          if (_age < 100) {
                            setState(() => _age++);
                          }
                        }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _weightSliderCard(c),
            const SizedBox(height: 12),
            _heightSliderCard(c),
          ],
        ),
      );

  Widget _genderButton(
    CFPalette c,
    String label,
    IconData icon,
    bool selected,
    VoidCallback onTap,
  ) =>
      Expanded(
        child: CFPressable(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: selected ? CF.volt : c.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? CF.volt : c.border,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 16,
                  color: selected ? CF.onVolt : c.textMuted,
                ),
                const SizedBox(width: 4),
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

  Widget _weightSliderCard(CFPalette c) {
    final displayVal = _unitSystem == _UnitSystem.metric
        ? _weightKg
        : BmiCalculator.kgToLbs(_weightKg);
    final unit = _unitSystem == _UnitSystem.metric ? 'kg' : 'lbs';
    final minVal = _unitSystem == _UnitSystem.metric ? 30.0 : 66.0;
    final maxVal = _unitSystem == _UnitSystem.metric ? 180.0 : 396.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(CF.rTile),
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const CFLabel('WEIGHT'),
              Row(
                children: [
                  _stepperButton(c, Icons.remove_rounded, () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      if (_unitSystem == _UnitSystem.metric) {
                        _weightKg = (_weightKg - 0.5).clamp(30.0, 180.0);
                      } else {
                        final lbs = BmiCalculator.kgToLbs(_weightKg) - 1.0;
                        _weightKg =
                            BmiCalculator.lbsToKg(lbs).clamp(30.0, 180.0);
                      }
                    });
                  }),
                  const SizedBox(width: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        displayVal.toStringAsFixed(1),
                        style: CFType.number(26, color: c.text),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        unit,
                        style: CFType.title(12, color: c.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  _stepperButton(c, Icons.add_rounded, () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      if (_unitSystem == _UnitSystem.metric) {
                        _weightKg = (_weightKg + 0.5).clamp(30.0, 180.0);
                      } else {
                        final lbs = BmiCalculator.kgToLbs(_weightKg) + 1.0;
                        _weightKg =
                            BmiCalculator.lbsToKg(lbs).clamp(30.0, 180.0);
                      }
                    });
                  }),
                ],
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: CF.volt,
              inactiveTrackColor: c.track,
              thumbColor: CF.volt,
              overlayColor: CF.volt.withValues(alpha: 0.16),
              trackHeight: 5,
            ),
            child: Slider(
              value: displayVal.clamp(minVal, maxVal),
              min: minVal,
              max: maxVal,
              onChanged: (val) {
                setState(() {
                  _weightKg = _unitSystem == _UnitSystem.metric
                      ? val
                      : BmiCalculator.lbsToKg(val);
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _heightSliderCard(CFPalette c) {
    final feet = (_heightCm / 30.48).floor();
    final inches = ((_heightCm % 30.48) / 2.54).round();

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(CF.rTile),
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const CFLabel('HEIGHT'),
              Row(
                children: [
                  _stepperButton(c, Icons.remove_rounded, () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _heightCm = (_heightCm - 1.0).clamp(100.0, 230.0);
                    });
                  }),
                  const SizedBox(width: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        _unitSystem == _UnitSystem.metric
                            ? '${_heightCm.round()}'
                            : '$feet\' $inches"',
                        style: CFType.number(26, color: c.text),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        _unitSystem == _UnitSystem.metric ? 'cm' : 'ft/in',
                        style: CFType.title(12, color: c.textMuted),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  _stepperButton(c, Icons.add_rounded, () {
                    HapticFeedback.lightImpact();
                    setState(() {
                      _heightCm = (_heightCm + 1.0).clamp(100.0, 230.0);
                    });
                  }),
                ],
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: CF.volt,
              inactiveTrackColor: c.track,
              thumbColor: CF.volt,
              overlayColor: CF.volt.withValues(alpha: 0.16),
              trackHeight: 5,
            ),
            child: Slider(
              value: _heightCm.clamp(100.0, 230.0),
              min: 100,
              max: 230,
              onChanged: (val) {
                setState(() => _heightCm = val);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepperButton(CFPalette c, IconData icon, VoidCallback onTap) =>
      CFPressable(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.border),
          ),
          child: Icon(icon, size: 16, color: c.text),
        ),
      );

  Widget _buildCategoriesBreakdown(CFPalette c, BmiCategory activeCategory) =>
      CFCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _categoryRow(
              c,
              'Underweight',
              '< 18.5',
              CF.fat,
              activeCategory == BmiCategory.severeUnderweight ||
                  activeCategory == BmiCategory.moderateUnderweight ||
                  activeCategory == BmiCategory.mildUnderweight,
            ),
            _categoryRow(
              c,
              'Normal weight',
              '18.5 – 24.9',
              CF.success,
              activeCategory == BmiCategory.normal,
            ),
            _categoryRow(
              c,
              'Overweight',
              '25.0 – 29.9',
              CF.warning,
              activeCategory == BmiCategory.overweight,
            ),
            _categoryRow(
              c,
              'Obese',
              '≥ 30.0',
              CF.error,
              activeCategory == BmiCategory.obeseClassI ||
                  activeCategory == BmiCategory.obeseClassII ||
                  activeCategory == BmiCategory.obeseClassIII,
            ),
          ],
        ),
      );

  Widget _categoryRow(
    CFPalette c,
    String label,
    String range,
    Color color,
    bool isActive,
  ) =>
      Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isActive ? color.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isActive ? color.withValues(alpha: 0.45) : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: CFType.title(
                  13.5,
                  color: isActive ? color : c.text,
                  weight: isActive ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
            Text(
              range,
              style: CFType.number(
                16,
                color: isActive ? color : c.textMuted,
              ),
            ),
            if (isActive) ...[
              const SizedBox(width: 8),
              Icon(Icons.check_circle_rounded, size: 16, color: color),
            ],
          ],
        ),
      );

  Widget _buildActionAdviceCard(CFPalette c, BmiResult result) => CFCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CFIconBadge(
              icon: Icons.psychology_rounded,
              color: CF.volt,
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CFLabel('COACH INSIGHTS', color: c.accentText),
                  const SizedBox(height: 6),
                  Text(
                    result.category.advice,
                    style: CFType.body(13, color: c.textMuted, height: 1.45),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
