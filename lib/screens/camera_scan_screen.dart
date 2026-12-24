import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/routes.dart';
import '../core/di/service_locator.dart';
import '../core/domain/entities/user_ai_limits_entity.dart';
import '../core/domain/repositories/ai_quota_repository.dart';
import '../core/domain/repositories/meal_repository.dart';
import '../core/services/entitlement_service.dart';
import '../core/services/home_data_refresh_notifier.dart';
import '../core/services/local_notification_service.dart';
import '../core/theme/cf_tokens.dart';
import '../core/utils/app_error_formatter.dart';
import '../features/coach/widgets/ai_quota_exceeded_dialog.dart';
import '../services/food_scan_service.dart';
import '../shared/widgets/cf_widgets.dart';

/// High-tech athletic camera and food scanner screen with VOLT HUD,
/// animated scan beam viewfinder, AI vision processing, and dark/light support.
class CameraScanScreen extends StatefulWidget {
  const CameraScanScreen({super.key, this.embedded = false});

  /// True when hosted inside the home bottom-navigation "Scan" tab.
  final bool embedded;

  @override
  State<CameraScanScreen> createState() => _CameraScanScreenState();
}

class _CameraScanScreenState extends State<CameraScanScreen>
    with SingleTickerProviderStateMixin {
  final _picker = ImagePicker();
  final _service = FoodScanService();

  late final AnimationController _laserController;
  bool _isScanning = false;
  bool _isFlashOn = false;
  List<VerifiedFoodItem> _results = [];
  File? _capturedImage;
  String _selectedMealType = 'lunch';
  Map<String, double> _editedWeights = {};

  /// Today's AI-scan allowance, shown in the pill above the shutter.
  UserAiLimitsEntity? _limits;

  AiQuotaRepository? get _quotaRepo =>
      sl.isRegistered<AiQuotaRepository>() ? sl<AiQuotaRepository>() : null;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
    unawaited(_loadLimits());
    // Re-read the allowance as soon as the user subscribes (or expires).
    if (sl.isRegistered<EntitlementService>()) {
      sl<EntitlementService>().addListener(_onEntitlementChanged);
    }
  }

  @override
  void dispose() {
    if (sl.isRegistered<EntitlementService>()) {
      sl<EntitlementService>().removeListener(_onEntitlementChanged);
    }
    _laserController.dispose();
    super.dispose();
  }

  void _onEntitlementChanged() => unawaited(_loadLimits());

  Future<void> _loadLimits() async {
    final repo = _quotaRepo;
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (repo == null || userId == null) {
      return;
    }
    try {
      final limits = await repo.getLimits(userId);
      if (mounted) {
        setState(() => _limits = limits);
      }
    } on Object catch (_) {}
  }

  Future<void> _pickAndScan(ImageSource source) async {
    await HapticFeedback.mediumImpact();
    final userId = Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    final quotaRepo = _quotaRepo;

    // 1. Non-consuming pre-check: out of free scans -> paywall immediately,
    //    without opening the camera first.
    if (quotaRepo != null) {
      final limits = await quotaRepo.getLimits(userId);
      if (limits.isScanLimitReached && !limits.isScanUnlimited) {
        if (!mounted) {
          return;
        }
        await AiQuotaExceededDialog.show(
          context,
          quotaType: 'scan',
          usedToday: limits.scansUsedToday,
          dailyLimit: limits.dailyScanLimit,
          planType: limits.planType,
        );
        return;
      }
    }

    try {
      final image = await _picker.pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 1440,
      );
      // Cancelled picker = no scan used.
      if (image == null || !mounted) {
        return;
      }

      // 2. A photo was really taken: now spend one scan, atomically.
      if (quotaRepo != null) {
        final quota = await quotaRepo.checkAndConsumeQuota(
          userId: userId,
          quotaType: 'scan',
        );
        if (!quota.allowed) {
          if (!mounted) {
            return;
          }
          await AiQuotaExceededDialog.show(
            context,
            quotaType: 'scan',
            usedToday: quota.usedToday,
            dailyLimit: quota.dailyLimit,
            planType: quota.planType,
          );
          return;
        }
        if (mounted) {
          setState(() {
            _limits = (_limits ?? UserAiLimitsEntity.freeDefault(userId))
                .copyWith(
              planType: quota.planType,
              scansUsedToday: quota.usedToday,
              dailyScanLimit: quota.dailyLimit,
            );
          });
        }
      }

      final file = File(image.path);
      setState(() {
        _capturedImage = file;
        _results = [];
        _isScanning = true;
      });

      final results = await _service.scanAndVerify(file);
      if (!mounted) {
        return;
      }

      setState(() {
        _results = results;
        _editedWeights = {for (final item in results) item.name: item.weightG};
        _isScanning = false;
      });

      if (results.isEmpty) {
        _showMessage(
          _service.lastError ??
              'No food detected. Ensure good lighting and a clear view.',
        );
      } else {
        await HapticFeedback.lightImpact();
      }
    } on Object catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _isScanning = false);
      _showMessage('Scan failed. Please check your connection and try again.');
    }
  }

  void _showMessage(String message) {
    final c = context.cf;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: CFType.body(13, color: c.text, weight: FontWeight.w600),
        ),
        backgroundColor: c.surface,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: c.border),
        ),
      ),
    );
  }

  double _weightFor(VerifiedFoodItem item) =>
      _editedWeights[item.name] ?? item.weightG;

  double _scaleFor(VerifiedFoodItem item) =>
      item.weightG <= 0 ? 1 : _weightFor(item) / item.weightG;

  double _total(num Function(VerifiedFoodItem item) field) =>
      _results.fold(0, (total, item) => total + field(item) * _scaleFor(item));

  void _retake() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _capturedImage = null;
      _results = [];
      _editedWeights = {};
    });
  }

  Future<void> _logMeal() async {
    await HapticFeedback.mediumImpact();
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      _showMessage('Please sign in to log a meal.');
      return;
    }
    if (_results.isEmpty) {
      _showMessage('No food items detected to log.');
      return;
    }
    try {
      final mealRepo = sl<MealRepository>();
      final now = DateTime.now();

      for (final item in _results) {
        final scale = _scaleFor(item);
        final calories = (item.calories * scale).round();
        final protein = item.proteinG * scale;
        final carbs = item.carbsG * scale;
        final fat = item.fatG * scale;
        final servingSize = _weightFor(item);

        await mealRepo.addFoodToMeal(
          userId: user.id,
          mealType: _selectedMealType.toLowerCase(),
          foodName: item.name,
          calories: calories,
          protein: protein,
          carbs: carbs,
          fat: fat,
          servingSize: servingSize,
          servingUnit: 'g',
          date: now,
        );
      }

      // Record food scan result into food_scans table (best-effort, non-fatal)
      try {
        final confidence =
            _results.fold<double>(0, (sum, item) => sum + item.confidence) /
                _results.length;
        await Supabase.instance.client.from('food_scans').insert({
          'user_id': user.id,
          'scan_result': {
            'items': _results.map((item) => item.toJson()).toList(),
            'total_calories': _total((item) => item.calories).round(),
          },
          'confidence': confidence,
          'scan_type': 'Gemini',
        });
      } on Object catch (scanError) {
        debugPrint(
          'Non-fatal: could not log scan history to food_scans: $scanError',
        );
      }

      // Trigger local notification
      final totalCalories = _total((item) => item.calories).round();
      final summaryNames = _results.map((e) => e.name).take(3).join(', ');
      unawaited(
        LocalNotificationService.instance.triggerMealLoggedNotification(
          mealType: _selectedMealType,
          foodName: summaryNames,
          calories: totalCalories,
        ),
      );

      HomeDataRefreshNotifier.instance.refresh();

      if (!mounted) {
        return;
      }
      _showMessage('Meal logged successfully to your daily diary!');

      if (widget.embedded) {
        _retake();
      } else {
        Navigator.of(context).pop();
      }
    } on Object catch (e) {
      if (mounted) {
        _showMessage(
          AppErrorFormatter.format(
            e,
            defaultMessage: 'Could not save meal. Please try again.',
          ),
        );
      }
    }
  }

  void _showTipsDialog() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.cf;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: c.border)),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CFSheetHandle(),
                Row(
                  children: [
                    const CFIconBadge(
                      icon: Icons.bolt_rounded,
                      color: CF.volt,
                      solid: true,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CFLabel('PRO TIPS', color: c.accentText),
                          const SizedBox(height: 2),
                          Text(
                            'AI SCANNING GUIDE',
                            style: CFType.display(22, color: c.text),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _buildTipItem(
                  ctx: ctx,
                  icon: Icons.wb_sunny_rounded,
                  title: 'Good Lighting',
                  desc:
                      'Avoid heavy shadows; natural daylight or bright room light works best.',
                ),
                const SizedBox(height: 12),
                _buildTipItem(
                  ctx: ctx,
                  icon: Icons.center_focus_strong_rounded,
                  title: 'Clear 45° Angle',
                  desc:
                      'Hold camera 20-30 cm directly above or angled slightly to see all portions.',
                ),
                const SizedBox(height: 12),
                _buildTipItem(
                  ctx: ctx,
                  icon: Icons.layers_rounded,
                  title: 'Separate Complex Dishes',
                  desc:
                      'Ensure side items and sauces are visible for high portion accuracy.',
                ),
                const SizedBox(height: 22),
                CFButton(
                  label: 'GOT IT',
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTipItem({
    required BuildContext ctx,
    required IconData icon,
    required String title,
    required String desc,
  }) {
    final c = ctx.cf;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: c.tile(radius: CF.rTile),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.border),
            ),
            child: Icon(icon, size: 18, color: c.accentText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: CFType.title(14, color: c.text)),
                const SizedBox(height: 3),
                Text(desc, style: CFType.body(12.5, color: c.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: CF.ink,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Image Background or Viewfinder Grid
            if (_capturedImage == null)
              _CameraViewfinder(laserController: _laserController)
            else
              Image.file(_capturedImage!, fit: BoxFit.cover),

            // 2. Crisp Top & Bottom Vignette Scrims
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xB30A0A0B),
                      Colors.transparent,
                      Colors.transparent,
                      Color(0xD90A0A0B),
                    ],
                    stops: [0.0, 0.22, 0.68, 1.0],
                  ),
                ),
              ),
            ),

            // 3. Top Action Bar & Mode Switcher
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: _buildTopBar(),
              ),
            ),

            // 4. Scanning & Analysis Overlay
            if (_isScanning) const _ScanningOverlay(),

            // 5. Results Sheet (When foods are detected)
            if (_results.isNotEmpty)
              _ResultsSheet(
                results: _results,
                selectedMealType: _selectedMealType,
                weightFor: _weightFor,
                scaleFor: _scaleFor,
                onMealTypeChanged: (value) =>
                    setState(() => _selectedMealType = value),
                onWeightChanged: (item, amount) => setState(() {
                  _editedWeights[item.name] =
                      (_weightFor(item) + amount).clamp(10, 1000).toDouble();
                }),
                onSetExactWeight: (item, weight) => setState(() {
                  _editedWeights[item.name] = weight;
                }),
                onRetake: _retake,
                onLogMeal: _logMeal,
                totalCalories: _total((item) => item.calories),
                totalProtein: _total((item) => item.proteinG),
                totalCarbs: _total((item) => item.carbsG),
                totalFat: _total((item) => item.fatG),
              ),

            // 6. Bottom Shutter Deck (Only when not viewing results and not scanning)
            if (_results.isEmpty && !_isScanning)
              Positioned(
                left: 16,
                right: 16,
                bottom: widget.embedded
                    ? MediaQuery.of(context).padding.bottom + 124
                    : MediaQuery.of(context).padding.bottom + 20,
                child: _buildBottomShutterDeck(),
              ),
          ],
        ),
      );

  Widget _buildTopBar() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            // Back button or compact AI Vision status pill
            if (!widget.embedded)
              _hudCircleButton(
                icon: Icons.arrow_back_rounded,
                onTap: () => Navigator.pop(context),
              )
            else
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: CF.ink.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(CF.rPill),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: CF.volt,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'AI',
                      style: CFType.label(
                        color: Colors.white,
                        size: 10.5,
                        weight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(width: 8),

            // Centered Scan Mode Switcher (Food vs Barcode) — scales cleanly on any width
            Expanded(
              child: Center(
                heightFactor: 1.0,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: CF.ink.withValues(alpha: 0.78),
                      borderRadius: BorderRadius.circular(CF.rPill),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Food Scan (Active)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: CF.volt,
                            borderRadius: BorderRadius.circular(CF.rPill),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.restaurant_rounded,
                                color: CF.onVolt,
                                size: 14,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'FOOD',
                                style: CFType.label(
                                  color: CF.onVolt,
                                  size: 11,
                                  weight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        // Barcode Scan (Tap switches)
                        CFPressable(
                          onTap: () => context.push(AppRoutes.barcode),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.qr_code_scanner_rounded,
                                  color: Colors.white.withValues(alpha: 0.75),
                                  size: 14,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  'BARCODE',
                                  style: CFType.label(
                                    color: Colors.white.withValues(alpha: 0.75),
                                    size: 11,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(width: 8),

            // Flash Toggle
            _hudCircleButton(
              icon: _isFlashOn
                  ? Icons.flash_on_rounded
                  : Icons.flash_off_rounded,
              iconColor: _isFlashOn ? CF.volt : Colors.white,
              borderColor:
                  _isFlashOn ? CF.volt.withValues(alpha: 0.65) : null,
              onTap: () => setState(() => _isFlashOn = !_isFlashOn),
            ),
            const SizedBox(width: 6),

            // Tips / Help
            _hudCircleButton(
              icon: Icons.help_outline_rounded,
              onTap: _showTipsDialog,
            ),
          ],
        ),
      );

  /// "2 of 3 free scans left today" / "PRO · Unlimited AI scans".
  Widget _buildScanQuotaPill() {
    final limits = _limits;
    if (limits == null) {
      return const SizedBox.shrink();
    }
    final isUnlimited = limits.isScanUnlimited;
    final reached = !isUnlimited && limits.isScanLimitReached;
    final label = isUnlimited
        ? 'PRO · UNLIMITED AI SCANS'
        : reached
            ? 'FREE SCANS USED · GO PRO'
            : '${limits.scansRemaining} OF ${limits.dailyScanLimit} FREE SCANS LEFT';
    final accent = reached ? CF.error : CF.volt;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: isUnlimited
            ? null
            : () {
                unawaited(HapticFeedback.selectionClick());
                context.push(AppRoutes.subscription);
              },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: CF.ink.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(CF.rPill),
            border: Border.all(color: accent.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isUnlimited
                    ? Icons.workspace_premium_rounded
                    : Icons.bolt_rounded,
                color: accent,
                size: 15,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: CFType.label(
                  color: accent,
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

  Widget _buildBottomShutterDeck() => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildScanQuotaPill(),
          // Guidance Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: CF.ink.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(CF.rPill),
              border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.bolt_rounded, color: CF.volt, size: 15),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Frame entire plate for precise macro estimates',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CFType.body(
                      12,
                      color: Colors.white.withValues(alpha: 0.9),
                      weight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          // Controls Row: Gallery, Volt Shutter, Manual Search
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Gallery Upload Button
              _buildDeckAction(
                icon: Icons.photo_library_rounded,
                label: 'GALLERY',
                onTap: () => _pickAndScan(ImageSource.gallery),
              ),

              // Raised Circular CF.volt Shutter Button
              CFPressable(
                haptic: false,
                onTap: () => _pickAndScan(ImageSource.camera),
                child: Container(
                  width: 82,
                  height: 82,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: CF.ink.withValues(alpha: 0.55),
                    border: Border.all(
                      color: CF.volt,
                      width: 2.5,
                    ),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: CF.volt,
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      color: CF.onVolt,
                      size: 30,
                    ),
                  ),
                ),
              ),

              // Manual Food Search Quick Access
              _buildDeckAction(
                icon: Icons.search_rounded,
                label: 'SEARCH',
                onTap: () => context.push(AppRoutes.foodSearch),
              ),
            ],
          ),
        ],
      );

  Widget _buildDeckAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) =>
      CFPressable(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: CF.ink.withValues(alpha: 0.72),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                ),
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              style: CFType.label(
                color: Colors.white.withValues(alpha: 0.78),
                size: 10,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );

  Widget _hudCircleButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
    Color? borderColor,
  }) =>
      CFPressable(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: CF.ink.withValues(alpha: 0.72),
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Icon(icon, color: iconColor, size: 19),
        ),
      );
}

/// High-tech athletic camera viewfinder with sharp VOLT corner brackets & scan beam.
class _CameraViewfinder extends StatelessWidget {
  const _CameraViewfinder({required this.laserController});

  final Animation<double> laserController;

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.expand,
        children: [
          // Deep matte athletic dark background
          const ColoredBox(color: CF.ink),

          // Centered Scanner Reticle with Animated VOLT Beam
          Center(
            child: SizedBox(
              width: 280,
              height: 280,
              child: AnimatedBuilder(
                animation: laserController,
                builder: (context, _) => CustomPaint(
                  painter: _ReticlePainter(progress: laserController.value),
                ),
              ),
            ),
          ),

          // Hint inside reticle
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: CF.volt.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: CF.volt.withValues(alpha: 0.35)),
                  ),
                  child: const Icon(
                    Icons.center_focus_strong_rounded,
                    color: CF.volt,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'CALFIT AI VISION',
                  style: CFType.display(20, color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'Align meal inside brackets',
                  style: CFType.body(
                    12.5,
                    color: Colors.white.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
}

/// Custom painter for sharp VOLT corner brackets and crisp animated scan beam.
class _ReticlePainter extends CustomPainter {
  _ReticlePainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle outer guide frame
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14)),
      guidePaint,
    );

    final bracketPaint = Paint()
      ..color = CF.volt
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.square;

    const cornerLen = 34.0;
    const cornerRadius = 10.0;

    // Top-Left
    final pathTL = Path()
      ..moveTo(0, cornerLen)
      ..lineTo(0, cornerRadius)
      ..arcToPoint(
        const Offset(cornerRadius, 0),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(cornerLen, 0);
    canvas.drawPath(pathTL, bracketPaint);

    // Top-Right
    final pathTR = Path()
      ..moveTo(size.width - cornerLen, 0)
      ..lineTo(size.width - cornerRadius, 0)
      ..arcToPoint(
        Offset(size.width, cornerRadius),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(size.width, cornerLen);
    canvas.drawPath(pathTR, bracketPaint);

    // Bottom-Left
    final pathBL = Path()
      ..moveTo(0, size.height - cornerLen)
      ..lineTo(0, size.height - cornerRadius)
      ..arcToPoint(
        Offset(cornerRadius, size.height),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(cornerLen, size.height);
    canvas.drawPath(pathBL, bracketPaint);

    // Bottom-Right
    final pathBR = Path()
      ..moveTo(size.width - cornerLen, size.height)
      ..lineTo(size.width - cornerRadius, size.height)
      ..arcToPoint(
        Offset(size.width, size.height - cornerRadius),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(size.width, size.height - cornerLen);
    canvas.drawPath(pathBR, bracketPaint);

    // Animated VOLT Scan Beam
    final laserY = 10 + progress * (size.height - 20);
    final laserRect = Rect.fromLTWH(8, laserY - 1.5, size.width - 16, 3);

    final beamPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          CF.volt.withValues(alpha: 0),
          CF.volt.withValues(alpha: 0.85),
          CF.voltSoft,
          CF.volt.withValues(alpha: 0.85),
          CF.volt.withValues(alpha: 0),
        ],
        stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(laserRect)
      ..strokeWidth = 2.5;

    canvas.drawLine(
      Offset(8, laserY),
      Offset(size.width - 8, laserY),
      beamPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ReticlePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Analyzing overlay with flat dark athletic card and VOLT indicator.
class _ScanningOverlay extends StatelessWidget {
  const _ScanningOverlay();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: CF.ink.withValues(alpha: 0.82),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
            margin: const EdgeInsets.symmetric(horizontal: 28),
            decoration: BoxDecoration(
              color: CF.dark.surface,
              borderRadius: BorderRadius.circular(CF.rCard),
              border: Border.all(color: CF.dark.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: CircularProgressIndicator(
                        strokeWidth: 3.5,
                        valueColor:
                            const AlwaysStoppedAnimation<Color>(CF.volt),
                        backgroundColor: CF.volt.withValues(alpha: 0.16),
                      ),
                    ),
                    const Icon(
                      Icons.bolt_rounded,
                      color: CF.volt,
                      size: 26,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(
                  'AI ANALYZING MEAL',
                  style: CFType.display(22, color: CF.dark.text),
                ),
                const SizedBox(height: 8),
                Text(
                  'Identifying food items, estimating portions, and matching nutrition data.',
                  textAlign: TextAlign.center,
                  style: CFType.body(13, color: CF.dark.textMuted),
                ),
              ],
            ),
          ),
        ),
      );
}

/// Results bottom sheet presenting scoreboard macros and detected food item cards.
class _ResultsSheet extends StatelessWidget {
  const _ResultsSheet({
    required this.results,
    required this.selectedMealType,
    required this.weightFor,
    required this.scaleFor,
    required this.onMealTypeChanged,
    required this.onWeightChanged,
    required this.onSetExactWeight,
    required this.onRetake,
    required this.onLogMeal,
    required this.totalCalories,
    required this.totalProtein,
    required this.totalCarbs,
    required this.totalFat,
  });

  final List<VerifiedFoodItem> results;
  final String selectedMealType;
  final double Function(VerifiedFoodItem) weightFor, scaleFor;
  final ValueChanged<String> onMealTypeChanged;
  final void Function(VerifiedFoodItem, double) onWeightChanged;
  final void Function(VerifiedFoodItem, double) onSetExactWeight;
  final VoidCallback onRetake, onLogMeal;
  final double totalCalories, totalProtein, totalCarbs, totalFat;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    return DraggableScrollableSheet(
      initialChildSize: 0.68,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (_, controller) => Container(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: c.border)),
        ),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 32),
          children: [
            const CFSheetHandle(),

            // Header Row: Title & Retake button
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CFLabel(
                        '${results.length} ITEM${results.length == 1 ? '' : 'S'} DETECTED',
                        color: c.accentText,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'SCAN RESULTS',
                        style: CFType.display(26, color: c.text),
                      ),
                    ],
                  ),
                ),
                CFPressable(
                  onTap: onRetake,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(CF.rPill),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.refresh_rounded,
                          size: 16,
                          color: c.text,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'RETAKE',
                          style: CFType.label(
                            color: c.text,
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
            const SizedBox(height: 16),

            // Meal Type Selector Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  CFChip(
                    label: 'Breakfast',
                    icon: Icons.wb_sunny_rounded,
                    selected: selectedMealType == 'breakfast',
                    onTap: () => onMealTypeChanged('breakfast'),
                  ),
                  const SizedBox(width: 8),
                  CFChip(
                    label: 'Lunch',
                    icon: Icons.lunch_dining_rounded,
                    selected: selectedMealType == 'lunch',
                    onTap: () => onMealTypeChanged('lunch'),
                  ),
                  const SizedBox(width: 8),
                  CFChip(
                    label: 'Dinner',
                    icon: Icons.dinner_dining_rounded,
                    selected: selectedMealType == 'dinner',
                    onTap: () => onMealTypeChanged('dinner'),
                  ),
                  const SizedBox(width: 8),
                  CFChip(
                    label: 'Snack',
                    icon: Icons.cookie_rounded,
                    selected: selectedMealType == 'snack',
                    onTap: () => onMealTypeChanged('snack'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Total Nutrition Scoreboard Card
            _buildNutritionHero(context),
            const SizedBox(height: 22),

            // Section Header
            const CFSectionHeader('INGREDIENTS'),

            // Food Items Cards
            ...results.map(
              (item) => _FoodItemCard(
                item: item,
                weight: weightFor(item),
                scale: scaleFor(item),
                onAdjust: (amount) => onWeightChanged(item, amount),
                onSetExactWeight: (w) => onSetExactWeight(item, w),
              ),
            ),
            const SizedBox(height: 14),

            // Main Primary CTA: Volt Log Meal
            CFButton(
              label: 'LOG MEAL · ${totalCalories.round()} KCAL',
              icon: Icons.check_circle_rounded,
              onPressed: onLogMeal,
            ),
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }

  Widget _buildNutritionHero(BuildContext context) {
    final c = context.cf;
    return CFCard(
      color: c.surfaceAlt,
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Row(
            children: [
              const CFIconBadge(
                icon: Icons.local_fire_department_rounded,
                color: CF.volt,
                solid: true,
                size: 46,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${totalCalories.round()}',
                          style: CFType.number(42, color: c.text),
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
                    const SizedBox(height: 2),
                    const CFLabel('TOTAL ESTIMATED ENERGY', size: 10),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: c.border),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _macroPill(
                  context,
                  label: 'PROTEIN',
                  value: '${totalProtein.toStringAsFixed(1)}g',
                  color: CF.protein,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _macroPill(
                  context,
                  label: 'CARBS',
                  value: '${totalCarbs.toStringAsFixed(1)}g',
                  color: CF.carbs,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _macroPill(
                  context,
                  label: 'FAT',
                  value: '${totalFat.toStringAsFixed(1)}g',
                  color: CF.fat,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _macroPill(
    BuildContext context, {
    required String label,
    required String value,
    required Color color,
  }) {
    final c = context.cf;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: c.isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: CFType.label(color: color, size: 10, weight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: CFType.number(20, color: c.text),
          ),
        ],
      ),
    );
  }
}

/// Food Item card with portion steppers, database verified chip, and macro stats.
class _FoodItemCard extends StatelessWidget {
  const _FoodItemCard({
    required this.item,
    required this.weight,
    required this.scale,
    required this.onAdjust,
    required this.onSetExactWeight,
  });

  final VerifiedFoodItem item;
  final double weight, scale;
  final ValueChanged<double> onAdjust;
  final ValueChanged<double> onSetExactWeight;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final confidenceColor = item.confidence >= 0.75
        ? CF.success
        : item.confidence >= 0.5
            ? CF.warning
            : CF.error;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CFCard(
        padding: const EdgeInsets.all(16),
        radius: CF.rTile,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Food Name & Condensed Calories
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: CFType.title(15.5, color: c.text),
                      ),
                      const SizedBox(height: 6),
                      _StatusChip(verified: item.dbVerified),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${(item.calories * scale).round()}',
                      style: CFType.number(26, color: c.accentText),
                    ),
                    CFLabel('KCAL', size: 9.5, color: c.textMuted),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Middle Row: Portion Stepper & Quick Weight Pills
            Row(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: c.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      _stepButton(
                        context,
                        Icons.remove_rounded,
                        () => onAdjust(-10),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '${weight.round()}g',
                          style: CFType.number(18, color: c.text),
                        ),
                      ),
                      _stepButton(
                        context,
                        Icons.add_rounded,
                        () => onAdjust(10),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Quick preset pills (50g, 100g, 150g, 200g)
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [50, 100, 150, 200].map((preset) {
                        final isSelected = (weight - preset).abs() < 1;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: CFPressable(
                            onTap: () => onSetExactWeight(preset.toDouble()),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected ? CF.volt : c.surfaceAlt,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? CF.volt : c.border,
                                ),
                              ),
                              child: Text(
                                '${preset}g',
                                style: CFType.title(
                                  12,
                                  color: isSelected ? CF.onVolt : c.textMuted,
                                  weight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Bottom Row: Macros & Confidence
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Wrap(
                  spacing: 10,
                  children: [
                    _miniMacro(
                      'P',
                      '${(item.proteinG * scale).toStringAsFixed(1)}g',
                      CF.protein,
                      c,
                    ),
                    _miniMacro(
                      'C',
                      '${(item.carbsG * scale).toStringAsFixed(1)}g',
                      CF.carbs,
                      c,
                    ),
                    _miniMacro(
                      'F',
                      '${(item.fatG * scale).toStringAsFixed(1)}g',
                      CF.fat,
                      c,
                    ),
                  ],
                ),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: confidenceColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${(item.confidence * 100).round()}% match',
                      style: CFType.body(11.5, color: c.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniMacro(String key, String value, Color color, CFPalette c) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$key ',
            style: CFType.label(color: color, size: 10, weight: FontWeight.w800),
          ),
          Text(
            value,
            style: CFType.body(12, color: c.textMuted, weight: FontWeight.w600),
          ),
        ],
      );

  Widget _stepButton(
    BuildContext context,
    IconData icon,
    VoidCallback action,
  ) =>
      CFPressable(
        onTap: action,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          child: Icon(
            icon,
            size: 16,
            color: context.cf.text,
          ),
        ),
      );
}

/// Verification chip indicating whether nutrition was matched in database.
class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.verified});

  final bool verified;

  @override
  Widget build(BuildContext context) {
    final color = verified ? CF.success : CF.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            verified ? Icons.verified_rounded : Icons.bolt_rounded,
            size: 12,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            verified ? 'VERIFIED DB' : 'AI ESTIMATED',
            style: CFType.label(color: color, size: 9.5, weight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}
