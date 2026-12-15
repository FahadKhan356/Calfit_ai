import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/data/models/nutrition_food.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/repositories/meal_repository.dart';
import '../../../../core/services/home_data_refresh_notifier.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../screens/food_search_screen.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../../food_search/data/datasources/nutrition_api_datasource.dart';
import '../../../meal_tracking/presentation/pages/meal_entry_screen.dart';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  /// Parses a raw scanner capture (1D barcode, QR code URL, GS1, or text)
  /// into either a candidate numeric barcode or a food search query.
  static ({String? barcode, String? searchQuery}) parseScannedCode(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return (barcode: null, searchQuery: null);
    }

    // 1. Direct standard numeric barcode (8 to 14 digits)
    final pureDigitsRegex = RegExp(r'^\d{8,14}$');
    if (pureDigitsRegex.hasMatch(text)) {
      return (barcode: text, searchQuery: null);
    }

    // 2. GS1 Application Identifier prefix: e.g. (01)05449000000996 or 0105449000000996
    final gs1Regex = RegExp(r'(?:\(01\)|01)(\d{13,14})');
    final gs1Match = gs1Regex.firstMatch(text);
    if (gs1Match != null) {
      return (barcode: gs1Match.group(1), searchQuery: null);
    }

    // 3. QR Code with URL (e.g. OpenFoodFacts link, product portal, or query parameters)
    if (text.startsWith('http://') || text.startsWith('https://')) {
      try {
        final uri = Uri.parse(text);
        // Check query parameters like ?code=, ?barcode=, ?gtin=, ?id=
        for (final param in ['code', 'barcode', 'gtin', 'ean', 'upc', 'id']) {
          final val = uri.queryParameters[param];
          if (val != null && pureDigitsRegex.hasMatch(val.trim())) {
            return (barcode: val.trim(), searchQuery: null);
          }
        }
        // Check path segments for 8-14 consecutive digits (e.g. /product/3017620422003)
        for (final segment in uri.pathSegments) {
          if (pureDigitsRegex.hasMatch(segment)) {
            return (barcode: segment, searchQuery: null);
          }
        }
        // Check for any 8-14 digit sequence in the URL
        final inUrlDigits = RegExp(r'(\d{8,14})').firstMatch(text);
        if (inUrlDigits != null) {
          return (barcode: inUrlDigits.group(1), searchQuery: null);
        }

        // If URL has no digits, use the last path segment as search query
        if (uri.pathSegments.isNotEmpty) {
          final lastSegment = uri.pathSegments.last;
          final cleanSegment =
              lastSegment.replaceAll(RegExp(r'[-_]'), ' ').trim();
          if (cleanSegment.isNotEmpty) {
            return (barcode: null, searchQuery: cleanSegment);
          }
        }
      } on Exception catch (_) {}
    }

    // 4. Any 8-14 consecutive digits in text (e.g. "EAN: 3017620422003")
    final anyDigits = RegExp(r'\b\d{8,14}\b').firstMatch(text);
    if (anyDigits != null) {
      return (barcode: anyDigits.group(0), searchQuery: null);
    }

    // 5. Otherwise, treat the scanned QR code content as a food search query
    return (barcode: null, searchQuery: text);
  }

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen>
    with SingleTickerProviderStateMixin {
  late final MobileScannerController _controller;
  late final AnimationController _laserController;
  late final Animation<double> _laserAnimation;

  bool _isProcessing = false;
  bool _isFlashOn = false;
  bool _hasCameraError = false;
  String? _cameraErrorMessage;

  // Curated popular barcodes for quick testing & simulator verification
  final List<Map<String, String>> _sampleBarcodes = const [
    {'name': 'Nutella', 'code': '3017620422003', 'emoji': '🍫'},
    {'name': 'Coca-Cola', 'code': '5449000000996', 'emoji': '🥤'},
    {'name': 'Quaker Oats', 'code': '0030000010204', 'emoji': '🥣'},
    {'name': 'Heinz Beans', 'code': '5000157024671', 'emoji': '🥫'},
    {'name': 'Oreo', 'code': '7622210286383', 'emoji': '🍪'},
    {'name': 'Philadelphia', 'code': '7622210449283', 'emoji': '🧀'},
  ];

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
    );

    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _laserAnimation = CurvedAnimation(
      parent: _laserController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _laserController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleBarcodeDetected(String barcode) async {
    final parsed = BarcodeScannerScreen.parseScannedCode(barcode);
    final barcodeToLookup = parsed.barcode;
    final searchFallback = parsed.searchQuery;

    if ((barcodeToLookup == null && searchFallback == null) || _isProcessing) {
      return;
    }

    setState(() => _isProcessing = true);
    unawaited(HapticFeedback.heavyImpact());

    // Pause scanner camera while displaying sheet/dialog
    try {
      await _controller.stop();
    } on Exception catch (_) {}

    final displayLabel = barcodeToLookup ?? searchFallback ?? barcode.trim();

    // Show loading modal/indicator
    if (!mounted) {
      return;
    }
    _showLoadingDialog(displayLabel);

    try {
      final api = sl<NutritionApiDataSource>();
      NutritionFood? food;

      // 1. First attempt: barcode lookup if numeric code is extracted
      if (barcodeToLookup != null) {
        food = await api.getProductByBarcode(barcodeToLookup);
      }

      // 2. Second attempt: search food query if QR code was text or barcode lookup returned null
      if (food == null && searchFallback != null && searchFallback.isNotEmpty) {
        final searchResults = await api.searchFoods(searchFallback);
        if (searchResults.isNotEmpty) {
          food = searchResults.first;
        }
      }

      if (!mounted) {
        return;
      }
      Navigator.of(context, rootNavigator: true).pop(); // dismiss loading

      if (food != null) {
        await _showProductFoundSheet(food, displayLabel);
      } else {
        await _showProductNotFoundSheet(displayLabel);
      }
    } on Object catch (e) {
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop(); // dismiss loading
        AppErrorFormatter.showFloatingSnackBar(
          context,
          error: e,
          customMessage: AppErrorFormatter.isNetworkError(e)
              ? AppErrorFormatter.noInternetMessage
              : 'Product lookup failed. Please try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
        // Resume scanner camera for next scan
        try {
          await _controller.start();
        } on Exception catch (_) {}
      }
    }
  }

  void _showLoadingDialog(String code) {
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          final c = ctx.cf;
          return PopScope(
            canPop: false,
            child: Dialog(
              backgroundColor: Colors.transparent,
              elevation: 0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(CF.rCard),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: CircularProgressIndicator(
                        color: CF.volt,
                        backgroundColor: CF.volt.withValues(alpha: 0.16),
                        strokeWidth: 3.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'LOOKING UP PRODUCT',
                      style: CFType.display(20, color: c.text),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Code: $code\nQuerying OpenFoodFacts Database',
                      textAlign: TextAlign.center,
                      style: CFType.body(12.5, color: c.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showProductFoundSheet(NutritionFood food, String barcode) async {
    final foodItem = FoodItem.fromNutritionFood(food);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FoodNutritionDetailSheet(
        food: foodItem,
        onMealAdded: (foodName, calories, protein, carbs, fat, mealType) async {
          unawaited(HapticFeedback.lightImpact());
          final user = Supabase.instance.client.auth.currentUser;
          final now = DateTime.now();

          if (user != null) {
            try {
              await sl<MealRepository>().addFoodToMeal(
                userId: user.id,
                mealType: mealType.toLowerCase(),
                foodName: foodName,
                calories: calories,
                protein: protein,
                carbs: carbs,
                fat: fat,
                servingSize: 100,
                servingUnit: 'g',
                date: now,
              );
              HomeDataRefreshNotifier.instance.refresh();
            } on Object catch (e) {
              debugPrint('Failed to save barcode meal to Supabase: $e');
            }
          }

          // Trigger local notification
          unawaited(
            LocalNotificationService.instance.triggerMealLoggedNotification(
              mealType: mealType,
              foodName: foodName,
              calories: calories,
            ),
          );

          if (!mounted) {
            return;
          }
          final c = context.cf;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: c.surface,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: c.border),
              ),
              content: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: CF.volt,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Added "$foodName" ($calories kcal) to $mealType!',
                      style: CFType.body(
                        13,
                        color: c.text,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showProductNotFoundSheet(String barcode) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final c = ctx.cf;
        return Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: c.border)),
          ),
          padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CFSheetHandle(),
              Center(
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: CF.error.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: CF.error.withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Icon(
                    Icons.search_off_rounded,
                    color: CF.error,
                    size: 28,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'PRODUCT NOT FOUND',
                textAlign: TextAlign.center,
                style: CFType.display(24, color: c.text),
              ),
              const SizedBox(height: 6),
              Text(
                'Barcode "$barcode" was not found in the OpenFoodFacts database.',
                textAlign: TextAlign.center,
                style: CFType.body(13, color: c.textMuted),
              ),
              const SizedBox(height: 22),
              CFButton(
                label: 'SEARCH FOOD BY NAME',
                icon: Icons.search_rounded,
                onPressed: () {
                  Navigator.pop(ctx);
                  unawaited(
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const FoodSearchScreen(mealType: 'lunch'),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              CFButton(
                label: 'SCAN ANOTHER ITEM',
                variant: CFButtonVariant.outline,
                onPressed: () => Navigator.pop(ctx),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showManualEntryDialog() {
    final controller = TextEditingController();
    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) {
          final c = ctx.cf;
          return AlertDialog(
            backgroundColor: c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(CF.rCard),
              side: BorderSide(color: c.border),
            ),
            title: Row(
              children: [
                const CFIconBadge(
                  icon: Icons.keyboard_rounded,
                  color: CF.volt,
                  solid: true,
                  size: 36,
                ),
                const SizedBox(width: 12),
                Text(
                  'ENTER BARCODE',
                  style: CFType.display(22, color: c.text),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Type the 8, 12, or 13-digit code located beneath the product barcode:',
                  style: CFType.body(13, color: c.textMuted),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  autofocus: true,
                  cursorColor: c.accentText,
                  style: CFType.number(22, color: c.text),
                  decoration: InputDecoration(
                    hintText: 'e.g. 3017620422003',
                    hintStyle: CFType.body(14, color: c.textFaint),
                    filled: true,
                    fillColor: c.surfaceAlt,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: c.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: c.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: CF.volt,
                        width: 1.8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            actions: [
              Row(
                children: [
                  Expanded(
                    child: CFButton(
                      label: 'CANCEL',
                      variant: CFButtonVariant.outline,
                      height: 46,
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CFButton(
                      label: 'LOOKUP',
                      height: 46,
                      onPressed: () {
                        final code = controller.text.trim();
                        if (code.isNotEmpty) {
                          Navigator.pop(ctx);
                          unawaited(_handleBarcodeDetected(code));
                        }
                      },
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final scanAreaSize = (size.width * 0.72).clamp(240.0, 310.0);

    return Scaffold(
      backgroundColor: CF.ink,
      body: Stack(
        children: [
          // 1. Camera View or Fallback
          Positioned.fill(
            child: _hasCameraError
                ? _buildCameraErrorView()
                : MobileScanner(
                    controller: _controller,
                    onDetect: (capture) {
                      if (_isProcessing) {
                        return;
                      }
                      final barcodes = capture.barcodes;
                      for (final barcode in barcodes) {
                        final raw = barcode.rawValue ?? barcode.displayValue;
                        if (raw != null && raw.trim().isNotEmpty) {
                          unawaited(_handleBarcodeDetected(raw));
                          break;
                        }
                      }
                    },
                    errorBuilder: (context, error) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && !_hasCameraError) {
                          setState(() {
                            _hasCameraError = true;
                            _cameraErrorMessage = error.errorCode.name;
                          });
                        }
                      });
                      return _buildCameraErrorView();
                    },
                  ),
          ),

          // 2. Cutout Overlay & Animated VOLT Laser
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _laserAnimation,
                builder: (context, _) => CustomPaint(
                  painter: _ScannerOverlayPainter(
                    scanAreaSize: scanAreaSize,
                    laserProgress: _laserAnimation.value,
                  ),
                ),
              ),
            ),
          ),

          // 3. Top Header Bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    // Back button
                    _buildHudIconButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/');
                        }
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'BARCODE SCAN',
                            style: CFType.display(22, color: Colors.white),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'Point at food packaging or QR code',
                            style: CFType.body(
                              12,
                              color: Colors.white.withValues(alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Torch Toggle
                    _buildHudIconButton(
                      icon: _isFlashOn
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      iconColor: _isFlashOn ? CF.volt : Colors.white,
                      borderColor:
                          _isFlashOn ? CF.volt.withValues(alpha: 0.65) : null,
                      onTap: () async {
                        try {
                          await _controller.toggleTorch();
                          setState(() => _isFlashOn = !_isFlashOn);
                        } on Object catch (_) {}
                      },
                    ),
                    const SizedBox(width: 8),
                    // Switch Camera
                    _buildHudIconButton(
                      icon: Icons.flip_camera_ios_rounded,
                      onTap: () async {
                        try {
                          await _controller.switchCamera();
                        } on Object catch (_) {}
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Bottom Controls & Quick Test Barcodes
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              top: false,
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: CF.dark.surface.withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(CF.rCard),
                  border: Border.all(color: CF.dark.border),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Quick testing header
                    Row(
                      children: [
                        const Icon(
                          Icons.bolt_rounded,
                          size: 16,
                          color: CF.volt,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'QUICK TEST BARCODES',
                          style: CFType.label(
                            color: CF.dark.textMuted,
                            size: 10.5,
                            weight: FontWeight.w800,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Tap to test',
                          style: CFType.body(11, color: CF.dark.textFaint),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Sample Barcodes Carousel
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _sampleBarcodes.map((sample) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: CFPressable(
                              onTap: () => unawaited(
                                _handleBarcodeDetected(sample['code']!),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: CF.dark.surfaceAlt,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: CF.dark.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      sample['emoji']!,
                                      style: const TextStyle(fontSize: 14),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      sample['name']!,
                                      style: CFType.title(
                                        12.5,
                                        color: CF.dark.text,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Manual entry CTA
                    CFButton(
                      label: 'ENTER BARCODE MANUALLY',
                      icon: Icons.keyboard_rounded,
                      height: 50,
                      onPressed: _showManualEntryDialog,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHudIconButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
    Color? borderColor,
  }) =>
      CFPressable(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: CF.ink.withValues(alpha: 0.72),
            shape: BoxShape.circle,
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.14),
            ),
          ),
          child: Icon(icon, color: iconColor, size: 19),
        ),
      );

  Widget _buildCameraErrorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: CF.volt.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: CF.volt.withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 34,
                  color: CF.volt,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'READY TO SCAN',
                style: CFType.display(24, color: Colors.white),
              ),
              const SizedBox(height: 8),
              Text(
                _cameraErrorMessage != null
                    ? 'Camera hardware is not available on this device.\nUse the sample barcodes below or enter any code manually.'
                    : 'Point your camera at any packaged food barcode to instantly pull nutritional data.',
                textAlign: TextAlign.center,
                style: CFType.body(13, color: CF.dark.textMuted),
              ),
            ],
          ),
        ),
      );
}

// ─────────────────────────────────────────────
//  VOLT Targeting Reticle & Animated Laser Painter
// ─────────────────────────────────────────────
class _ScannerOverlayPainter extends CustomPainter {
  _ScannerOverlayPainter({
    required this.scanAreaSize,
    required this.laserProgress,
  });

  final double scanAreaSize;
  final double laserProgress;

  @override
  void paint(Canvas canvas, Size size) {
    final scanRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.40),
      width: scanAreaSize,
      height: scanAreaSize * 0.85,
    );

    // 1. Dim athletic scrim cutout
    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()
      ..addRRect(RRect.fromRectAndRadius(scanRect, const Radius.circular(18)));

    final overlayPath =
        Path.combine(PathOperation.difference, backgroundPath, cutoutPath);
    final overlayPaint = Paint()
      ..color = CF.ink.withValues(alpha: 0.68)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, overlayPaint);

    // Subtle cutout guide outline
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(scanRect, const Radius.circular(18)),
      guidePaint,
    );

    // 2. Sharp VOLT corner brackets
    final cornerPaint = Paint()
      ..color = CF.volt
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;

    const cornerLength = 28.0;
    const cornerRadius = 14.0;

    // Corner brackets (TL, TR, BL, BR)
    canvas
      ..drawPath(
        Path()
          ..moveTo(scanRect.left, scanRect.top + cornerLength)
          ..lineTo(scanRect.left, scanRect.top + cornerRadius)
          ..arcToPoint(
            Offset(scanRect.left + cornerRadius, scanRect.top),
            radius: const Radius.circular(cornerRadius),
          )
          ..lineTo(scanRect.left + cornerLength, scanRect.top),
        cornerPaint,
      )
      ..drawPath(
        Path()
          ..moveTo(scanRect.right - cornerLength, scanRect.top)
          ..lineTo(scanRect.right - cornerRadius, scanRect.top)
          ..arcToPoint(
            Offset(scanRect.right, scanRect.top + cornerRadius),
            radius: const Radius.circular(cornerRadius),
          )
          ..lineTo(scanRect.right, scanRect.top + cornerLength),
        cornerPaint,
      )
      ..drawPath(
        Path()
          ..moveTo(scanRect.left, scanRect.bottom - cornerLength)
          ..lineTo(scanRect.left, scanRect.bottom - cornerRadius)
          ..arcToPoint(
            Offset(scanRect.left + cornerRadius, scanRect.bottom),
            radius: const Radius.circular(cornerRadius),
          )
          ..lineTo(scanRect.left + cornerLength, scanRect.bottom),
        cornerPaint,
      )
      ..drawPath(
        Path()
          ..moveTo(scanRect.right - cornerLength, scanRect.bottom)
          ..lineTo(scanRect.right - cornerRadius, scanRect.bottom)
          ..arcToPoint(
            Offset(scanRect.right, scanRect.bottom - cornerRadius),
            radius: const Radius.circular(cornerRadius),
          )
          ..lineTo(scanRect.right, scanRect.bottom - cornerLength),
        cornerPaint,
      );

    // 3. Animated VOLT Laser Line
    final laserY = scanRect.top + 12 + ((scanRect.height - 24) * laserProgress);
    final laserRect = Rect.fromLTWH(
      scanRect.left + 10,
      laserY - 1.5,
      scanRect.width - 20,
      3,
    );

    final laserPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Colors.transparent,
          CF.volt,
          CF.voltSoft,
          CF.volt,
          Colors.transparent,
        ],
        stops: [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(laserRect)
      ..strokeWidth = 2.8
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(scanRect.left + 10, laserY),
      Offset(scanRect.right - 10, laserY),
      laserPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) =>
      oldDelegate.laserProgress != laserProgress ||
      oldDelegate.scanAreaSize != scanAreaSize;
}
