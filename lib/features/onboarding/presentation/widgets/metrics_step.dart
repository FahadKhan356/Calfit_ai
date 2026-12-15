import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import 'onboarding_step_scaffold.dart';

/// Step 2 — Biological Metrics (age, gender, height, weight).
class MetricsStep extends StatefulWidget {
  const MetricsStep({
    required this.onBack,
    required this.onContinue,
    this.initialData,
    super.key,
  });

  final VoidCallback onBack;
  final ValueChanged<Map<String, dynamic>> onContinue;
  final Map<String, dynamic>? initialData;

  @override
  State<MetricsStep> createState() => _MetricsStepState();
}

class _MetricsStepState extends State<MetricsStep> {
  final _nameController = TextEditingController();
  int _age = 25;
  String _gender = 'female';
  double _heightCm = 170;
  double _weightKg = 70;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData;
    if (data != null) {
      final name = data['name'];
      if (name is String && name.trim().isNotEmpty) {
        _nameController.text = name.trim();
      }
      final age = data['age'];
      if (age is num) {
        _age = age.toInt().clamp(14, 100);
      }
      final gender = data['gender'];
      if (gender is String && (gender == 'male' || gender == 'female')) {
        _gender = gender;
      }
      final height = data['height_cm'];
      if (height is num) {
        _heightCm = height.toDouble().clamp(130, 220);
      }
      final weight = data['weight_kg'];
      if (weight is num) {
        _weightKg = weight.toDouble().clamp(35, 180);
      }
    }
  }

  @override
  void didUpdateWidget(covariant MetricsStep oldWidget) {
    super.didUpdateWidget(oldWidget);
    final data = widget.initialData;
    if (data != null && data != oldWidget.initialData) {
      final name = data['name'];
      if (name is String && name.trim().isNotEmpty) {
        _nameController.text = name.trim();
      }
      final age = data['age'];
      if (age is num) {
        _age = age.toInt().clamp(14, 100);
      }
      final gender = data['gender'];
      if (gender is String && (gender == 'male' || gender == 'female')) {
        _gender = gender;
      }
      final height = data['height_cm'];
      if (height is num) {
        _heightCm = height.toDouble().clamp(130, 220);
      }
      final weight = data['weight_kg'];
      if (weight is num) {
        _weightKg = weight.toDouble().clamp(35, 180);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _continue() {
    HapticFeedback.lightImpact();
    widget.onContinue({
      'name': _nameController.text.trim().isEmpty
          ? null
          : _nameController.text.trim(),
      'age': _age,
      'gender': _gender,
      'height_cm': _heightCm,
      'weight_kg': _weightKg,
    });
  }

  @override
  Widget build(BuildContext context) => OnboardingStepScaffold(
        title: 'Tell us about you',
        subtitle: 'We use these metrics to calculate your BMR & TDEE.',
        showBack: true,
        buttonLabel: 'Continue',
        onBack: () {
          HapticFeedback.lightImpact();
          widget.onBack();
        },
        onPrimary: _continue,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CFLabel('YOUR NAME'),
            const SizedBox(height: 8),
            _NameField(controller: _nameController),
            const SizedBox(height: 20),

            const CFLabel('AGE'),
            const SizedBox(height: 8),
            _StepperField(
              value: _age,
              unit: 'yrs',
              onDecrement: () {
                HapticFeedback.selectionClick();
                setState(() => _age = (_age - 1).clamp(14, 100));
              },
              onIncrement: () {
                HapticFeedback.selectionClick();
                setState(() => _age = (_age + 1).clamp(14, 100));
              },
            ),
            const SizedBox(height: 20),

            const CFLabel('GENDER'),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _GenderToggle(
                    label: 'Female',
                    icon: Icons.female_rounded,
                    isSelected: _gender == 'female',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _gender = 'female');
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _GenderToggle(
                    label: 'Male',
                    icon: Icons.male_rounded,
                    isSelected: _gender == 'male',
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _gender = 'male');
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            const CFLabel('HEIGHT'),
            const SizedBox(height: 8),
            _SliderField(
              value: _heightCm,
              min: 130,
              max: 220,
              unit: 'cm',
              onChanged: (v) => setState(() => _heightCm = v),
            ),
            const SizedBox(height: 20),

            const CFLabel('CURRENT WEIGHT'),
            const SizedBox(height: 8),
            _SliderField(
              value: _weightKg,
              min: 35,
              max: 180,
              unit: 'kg',
              onChanged: (v) => setState(() => _weightKg = v),
            ),
          ],
        ),
      );
}

class _StepperField extends StatelessWidget {
  const _StepperField({
    required this.value,
    required this.unit,
    required this.onDecrement,
    required this.onIncrement,
  });

  final int value;
  final String unit;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      radius: CF.rTile,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _StepButton(icon: Icons.remove_rounded, onTap: onDecrement),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '$value',
                style: CFType.number(40, color: c.text),
              ),
              const SizedBox(width: 5),
              Text(
                unit,
                style: CFType.title(14, color: c.textMuted, weight: FontWeight.w600),
              ),
            ],
          ),
          _StepButton(icon: Icons.add_rounded, onTap: onIncrement),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: c.border),
        ),
        child: Icon(icon, color: c.text, size: 22),
      ),
    );
  }
}

class _GenderToggle extends StatelessWidget {
  const _GenderToggle({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? CF.volt : c.surface,
          borderRadius: BorderRadius.circular(CF.rTile),
          border: Border.all(
            color: isSelected ? CF.volt : c.border,
            width: isSelected ? 1.8 : 1.0,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: isSelected ? CF.onVolt : c.textMuted,
              size: 28,
            ),
            const SizedBox(height: 4),
            Text(
              label.toUpperCase(),
              style: CFType.label(
                color: isSelected ? CF.onVolt : c.text,
                size: 12,
                weight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderField extends StatelessWidget {
  const _SliderField({
    required this.value,
    required this.min,
    required this.max,
    required this.unit,
    required this.onChanged,
  });

  final double value;
  final double min;
  final double max;
  final String unit;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      radius: CF.rTile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value.toStringAsFixed(0),
                    style: CFType.number(42, color: c.text),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: CFType.title(
                      15,
                      color: c.accentText,
                      weight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              Text(
                '${min.toStringAsFixed(0)}–${max.toStringAsFixed(0)} $unit',
                style: CFType.label(color: c.textFaint, size: 10),
              ),
            ],
          ),
          SliderTheme(
            data: SliderThemeData(
              activeTrackColor: CF.volt,
              inactiveTrackColor: c.track,
              thumbColor: CF.volt,
              overlayColor: CF.volt.withValues(alpha: 0.16),
              trackHeight: 5,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
            ),
            child: Slider(
              value: value,
              min: min,
              max: max,
              divisions: (max - min).round(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _NameField extends StatelessWidget {
  const _NameField({required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return TextField(
      controller: controller,
      textCapitalization: TextCapitalization.words,
      cursorColor: CF.volt,
      style: CFType.body(15, color: c.text, weight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: 'e.g. Alex',
        hintStyle: CFType.body(14, color: c.textFaint),
        prefixIcon: Icon(
          Icons.person_outline_rounded,
          color: c.textMuted,
          size: 20,
        ),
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
