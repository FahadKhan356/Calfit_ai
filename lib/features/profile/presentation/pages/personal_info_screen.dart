import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/services/avatar_uploader.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../../../shared/widgets/network_error_widget.dart';
import '../../data/models/user_profile_model.dart';
import '../../domain/repositories/profile_repository.dart';

/// Options reused from the onboarding flow so the edit screen stays consistent
/// with what is actually stored in the database.
const _genders = ['male', 'female', 'other'];
const _activityLevels = [
  ['sedentary', 'Sedentary'],
  ['lightly_active', 'Lightly Active'],
  ['moderately_active', 'Moderately Active'],
  ['very_active', 'Very Active'],
];
const _goalTypes = [
  ['weight_loss', 'Weight Loss'],
  ['muscle_gain', 'Muscle Gain'],
  ['maintenance', 'Maintain Weight'],
  ['weight_gain', 'Healthy Weight Gain'],
];
const _diets = [
  ['balanced', 'Balanced'],
  ['high_protein', 'High Protein'],
  ['keto', 'Keto'],
  ['vegan', 'Vegan'],
];

// ─────────────────────────────────────────────
//  Personal Information Screen
// ─────────────────────────────────────────────
class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  UserProfileModel? _profile;
  bool _loading = true;
  bool _saving = false;
  dynamic _error;

  // Controllers (populated once profile is loaded).
  final _nameCtrl = TextEditingController();
  final _ageCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _goalWeightCtrl = TextEditingController();
  final _workoutCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();

  String _gender = 'female';
  String _activityLevel = 'sedentary';
  String _goalType = 'maintenance';
  String _dietPreference = 'balanced';
  String? _avatarUrl; // Local display URL; set when loaded or after upload.
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    _goalWeightCtrl.dispose();
    _workoutCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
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
      final profile = await sl<ProfileRepository>().fetchUserProfile(user.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _profile = profile;
        _loading = false;
        _error = null;
        _populate(profile);
      });
    } on Object catch (e) {
      debugPrint('PersonalInfo load error: $e');
      if (mounted) {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  void _populate(UserProfileModel p) {
    _nameCtrl.text = p.name ?? '';
    _ageCtrl.text = p.age?.toString() ?? '';
    _heightCtrl.text = _fmtNum(p.heightCm);
    _weightCtrl.text = _fmtNum(p.weightKg);
    _goalWeightCtrl.text = _fmtNum(p.goalWeightKg);
    _workoutCtrl.text = p.workoutFrequency?.toString() ?? '';
    _bioCtrl.text = p.bio ?? '';
    _gender = p.gender ?? 'female';
    _activityLevel = p.activityLevel ?? 'sedentary';
    _goalType = p.goalType ?? 'maintenance';
    _dietPreference = p.dietPreference ?? 'balanced';
    _avatarUrl = p.avatarUrl;
  }

  static String _fmtNum(double? v) => v == null
      ? ''
      : (v == v.roundToDouble() ? v.toInt().toString() : v.toString());

  String _initials() {
    final raw = _nameCtrl.text.trim();
    if (raw.isEmpty) {
      return '';
    }
    final parts = raw.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts[0][0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  /// Lets the user pick a photo and upload it to Supabase Storage, then keeps
  /// the returned public URL so it can be saved with the profile.
  Future<void> _pickAndUploadAvatar() async {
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

      setState(() => _uploading = true);
      final bytes = await picked.readAsBytes();

      final url = await AvatarUploader.upload(
        userId: user.id,
        bytes: bytes,
      );

      if (!mounted) {
        return;
      }
      setState(() {
        _avatarUrl = url;
        _uploading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Photo ready — tap Save to apply it',
            style: CFType.body(13, color: CF.onVolt, weight: FontWeight.w700),
          ),
          backgroundColor: CF.volt,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on Object catch (e) {
      debugPrint('Avatar upload error: $e');
      debugPrint('Avatar upload error type: ${e.runtimeType}');
      if (e is StorageException) {
        debugPrint('Avatar StorageException status=${e.statusCode} '
            'msg=${e.message}');
      }
      if (!mounted) {
        return;
      }
      setState(() => _uploading = false);
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: e,
        customMessage: AppErrorFormatter.isNetworkError(e)
            ? AppErrorFormatter.noInternetMessage
            : 'Could not upload photo. Please try again.',
      );
    }
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) {
      return;
    }
    final base = _profile;
    if (base == null) {
      return;
    }

    setState(() => _saving = true);
    try {
      final updated = base.copyWith(
        name: _nameCtrl.text.trim().isEmpty ? null : _nameCtrl.text.trim(),
        age: int.tryParse(_ageCtrl.text.trim()),
        heightCm: double.tryParse(_heightCtrl.text.trim()),
        weightKg: double.tryParse(_weightCtrl.text.trim()),
        goalWeightKg: double.tryParse(_goalWeightCtrl.text.trim()),
        workoutFrequency: int.tryParse(_workoutCtrl.text.trim()),
        bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
        gender: _gender,
        activityLevel: _activityLevel,
        goalType: _goalType,
        dietPreference: _dietPreference,
        avatarUrl: _avatarUrl,
      );

      final repo = sl<ProfileRepository>();
      // Persist profile + goals, then re-run the calculators so the daily
      // calorie/macro/water targets update from the new metrics.
      await repo.updateUserProfile(updated);
      final recalculated = await repo.recalculateGoals(updated);

      if (!mounted) {
        return;
      }
      setState(() {
        _profile = recalculated;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Personal information updated',
            style: CFType.body(13, color: CF.onVolt, weight: FontWeight.w700),
          ),
          backgroundColor: CF.volt,
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.of(context).pop(recalculated);
    } on Object catch (e) {
      debugPrint('PersonalInfo save error: $e');
      if (!mounted) {
        return;
      }
      setState(() => _saving = false);
      AppErrorFormatter.showFloatingSnackBar(
        context,
        error: e,
        customMessage: AppErrorFormatter.isNetworkError(e)
            ? AppErrorFormatter.noInternetMessage
            : 'Could not save personal information. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const CFScreenHeader(
              title: 'PERSONAL INFO',
              subtitle: 'ATHLETE PROFILE',
            ),
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(color: c.accentText),
                    )
                  : _profile == null
                      ? _buildError()
                      : _buildForm(c),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _profile == null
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
                    label: 'SAVE CHANGES',
                    icon: Icons.check_rounded,
                    loading: _saving,
                    onPressed: _saving ? null : _save,
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildError() => NetworkErrorWidget(
        error: _error,
        onRetry: () {
          setState(() {
            _loading = true;
            _profile = null;
            _error = null;
          });
          _load();
        },
      );

  Widget _buildForm(CFPalette c) {
    final profile = _profile!;
    final initials = _initials();

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(CF.pagePad, 8, CF.pagePad, 28),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Avatar Picker ──
            Center(
              child: Column(
                children: [
                  CFPressable(
                    onTap: _uploading ? () {} : _pickAndUploadAvatar,
                    child: SizedBox(
                      width: 112,
                      height: 112,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 112,
                            height: 112,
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
                                            _avatarFallback(c, initials),
                                      )
                                    : _avatarFallback(c, initials),
                              ),
                            ),
                          ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: CF.volt,
                                border: Border.all(color: c.bg, width: 2.5),
                              ),
                              child: _uploading
                                  ? const Padding(
                                      padding: EdgeInsets.all(8),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: CF.onVolt,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt_rounded,
                                      size: 18,
                                      color: CF.onVolt,
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  CFPressable(
                    onTap: _uploading ? () {} : _pickAndUploadAvatar,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(CF.rPill),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.photo_library_rounded,
                            size: 15,
                            color: c.accentText,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'CHANGE PHOTO',
                            style: CFType.label(
                              color: c.accentText,
                              size: 11,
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
            const SizedBox(height: 24),

            // ── Profile Card ──
            const CFSectionHeader('PROFILE'),
            CFCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Column(
                children: [
                  _textField(
                    c,
                    _nameCtrl,
                    'Full Name',
                    Icons.badge_rounded,
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) {
                        return 'Please enter your name';
                      }
                      return null;
                    },
                  ),
                  _dropdownField(
                    c,
                    'Gender',
                    Icons.wc_rounded,
                    _genders,
                    _gender,
                    (v) => setState(() => _gender = v!),
                    labelResolver: (it) {
                      final s = it as String;
                      return s.isEmpty
                          ? s
                          : '${s[0].toUpperCase()}${s.substring(1)}';
                    },
                  ),
                  _textField(
                    c,
                    _bioCtrl,
                    'Bio (optional)',
                    Icons.notes_rounded,
                    maxLines: 3,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ── Body Metrics Card ──
            const CFSectionHeader('BODY METRICS'),
            CFCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Column(
                children: [
                  _textField(
                    c,
                    _ageCtrl,
                    'Age',
                    Icons.cake_rounded,
                    keyboardType: TextInputType.number,
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _textField(
                          c,
                          _heightCtrl,
                          'Height (cm)',
                          Icons.height_rounded,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: _textField(
                          c,
                          _weightCtrl,
                          'Weight (kg)',
                          Icons.scale_rounded,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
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
                    ],
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _textField(
                          c,
                          _goalWeightCtrl,
                          'Goal Weight (kg)',
                          Icons.track_changes_rounded,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: _textField(
                          c,
                          _workoutCtrl,
                          'Workouts / wk',
                          Icons.fitness_center_rounded,
                          keyboardType: TextInputType.number,
                          validator: (v) {
                            if (v != null &&
                                v.trim().isNotEmpty &&
                                int.tryParse(v.trim()) == null) {
                              return 'Invalid';
                            }
                            return null;
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // ── Activity & Goals Card ──
            const CFSectionHeader('ACTIVITY & GOALS'),
            CFCard(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Column(
                children: [
                  _dropdownField(
                    c,
                    'Activity Level',
                    Icons.directions_run_rounded,
                    _activityLevels,
                    _activityLevel,
                    (v) => setState(() => _activityLevel = v!),
                    valueOf: (pair) => pair[0] as String,
                  ),
                  _dropdownField(
                    c,
                    'Primary Goal',
                    Icons.flag_rounded,
                    _goalTypes,
                    _goalType,
                    (v) => setState(() => _goalType = v!),
                    valueOf: (pair) => pair[0] as String,
                  ),
                  _dropdownField(
                    c,
                    'Diet Preference',
                    Icons.restaurant_rounded,
                    _diets,
                    _dietPreference,
                    (v) => setState(() => _dietPreference = v!),
                    valueOf: (pair) => pair[0] as String,
                  ),
                ],
              ),
            ),

            // ── BMI Summary Card ──
            if (profile.bmi != null) ...[
              const SizedBox(height: 24),
              CFCard(
                child: Row(
                  children: [
                    const CFIconBadge(
                      icon: Icons.calculate_rounded,
                      color: CF.weight,
                      size: 48,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CFLabel('CURRENT BMI'),
                          const SizedBox(height: 4),
                          Text(
                            'Auto-calculated from height & weight',
                            style: CFType.body(12, color: c.textMuted),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      profile.bmi!.toString(),
                      style: CFType.number(36, color: c.accentText),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _avatarFallback(CFPalette c, String initials) => Center(
        child: initials.isNotEmpty
            ? Text(
                initials,
                style: CFType.display(36, color: c.accentText),
              )
            : Icon(
                Icons.person_rounded,
                size: 48,
                color: c.accentText,
              ),
      );

  InputDecoration _inputDecoration(
    CFPalette c, {
    required String label,
    required IconData icon,
  }) =>
      InputDecoration(
        labelText: label,
        labelStyle: CFType.body(13, color: c.textMuted),
        floatingLabelStyle: CFType.label(
          color: c.accentText,
          size: 11,
          weight: FontWeight.w700,
        ),
        prefixIcon: Icon(icon, size: 19, color: c.textMuted),
        filled: true,
        fillColor: c.surfaceAlt,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: const BorderSide(color: CF.volt, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: const BorderSide(color: CF.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          borderSide: const BorderSide(color: CF.error, width: 1.6),
        ),
      );

  Widget _textField(
    CFPalette c,
    TextEditingController ctrl,
    String label,
    IconData icon, {
    String? Function(String?)? validator,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: ctrl,
          validator: validator,
          maxLines: maxLines,
          keyboardType: keyboardType,
          cursorColor: CF.volt,
          style: CFType.body(14, color: c.text, weight: FontWeight.w600),
          decoration: _inputDecoration(c, label: label, icon: icon),
        ),
      );

  Widget _dropdownField(
    CFPalette c,
    String label,
    IconData icon,
    List<dynamic> options,
    String currentValue,
    ValueChanged<String?> onChanged, {
    String Function(dynamic)? valueOf,
    String Function(dynamic)? labelResolver,
  }) {
    final textResolver = labelResolver ??
        (valueOf == null
            ? (dynamic it) => it as String
            : (dynamic it) => it[1] as String);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        initialValue: currentValue,
        dropdownColor: c.surface,
        icon: Icon(
          Icons.keyboard_arrow_down_rounded,
          color: c.accentText,
          size: 22,
        ),
        decoration: _inputDecoration(c, label: label, icon: icon),
        items: options.map((o) {
          final value = valueOf == null ? (o as String) : valueOf(o);
          return DropdownMenuItem<String>(
            value: value,
            child: Text(
              textResolver(o),
              style: CFType.body(14, color: c.text, weight: FontWeight.w600),
            ),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }
}
