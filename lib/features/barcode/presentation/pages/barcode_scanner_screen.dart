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
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../screens/food_search_screen.dart';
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
    } catch (e) {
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
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1714),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF3D2F27), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.6),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 44,
                  height: 44,
                  child: CircularProgressIndicator(
                    color: Color(0xFF8F5BFF),
                    strokeWidth: 3.5,
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Looking Up Product...',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Barcode: $code\nQuerying OpenFoodFacts Database',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFB8A79B),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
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
            } catch (e) {
              debugPrint('Failed to save barcode meal to Supabase: $e');
            }
          }

          // Trigger local notification
          LocalNotificationService.instance.triggerMealLoggedNotification(
            mealType: mealType,
            foodName: foodName,
            calories: calories,
          );

          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFF10B981),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Added "$foodName" ($calories kcal) to $mealType!',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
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
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1714),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: const Color(0xFF3D2F27)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4.5,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF3D2F27),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
            ),
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(
                color: Color(0xFF331A18),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                color: Color(0xFFFF6B6B),
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Product Not Found',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: Color(0xFFFAF4EE),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Barcode "$barcode" was not found in OpenFoodFacts database.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFFB8A79B),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const FoodSearchScreen(mealType: 'lunch'),
                  ),
                );
              },
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('Search Food by Name'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF8F5BFF),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.pop(ctx),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF3D2F27)),
                foregroundColor: const Color(0xFFFAF4EE),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Scan Another Item'),
            ),
          ],
        ),
      ),
    );
  }

  void _showManualEntryDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1714),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF3D2F27), width: 1.2),
        ),
        title: const Row(
          children: [
            Icon(Icons.keyboard_rounded, color: Color(0xFF8F5BFF), size: 22),
            SizedBox(width: 10),
            Text(
              'Enter Barcode',
              style: TextStyle(
                color: Color(0xFFFAF4EE),
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Type the 8, 12, or 13-digit code located beneath the product barcode:',
              style: TextStyle(color: Color(0xFFB8A79B), fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              autofocus: true,
              style: const TextStyle(
                color: Color(0xFFFAF4EE),
                fontSize: 16,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
              decoration: InputDecoration(
                hintText: 'e.g. 3017620422003',
                hintStyle: TextStyle(
                  color: const Color(0xFFB8A79B).withValues(alpha: 0.5),
                ),
                filled: true,
                fillColor: const Color(0xFF29201B),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF3D2F27)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF3D2F27)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: Color(0xFF8F5BFF), width: 1.8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFFB8A79B))),
          ),
          ElevatedButton(
            onPressed: () {
              final code = controller.text.trim();
              if (code.isNotEmpty) {
                Navigator.pop(ctx);
                _handleBarcodeDetected(code);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF8F5BFF),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('Lookup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final scanAreaSize = (size.width * 0.72).clamp(240.0, 310.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // 1. Camera View or Fallback
          Positioned.fill(
            child: _hasCameraError
                ? _buildCameraErrorView()
                : MobileScanner(
                    controller: _controller,
                    onDetect: (capture) {
                      if (_isProcessing) return;
                      final barcodes = capture.barcodes;
                      for (final barcode in barcodes) {
                        final raw = barcode.rawValue ?? barcode.displayValue;
                        if (raw != null && raw.trim().isNotEmpty) {
                          _handleBarcodeDetected(raw);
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

          // 2. Cutout Overlay & Laser
          Positioned.fill(
            child: CustomPaint(
              painter: _ScannerOverlayPainter(
                scanAreaSize: scanAreaSize,
                laserProgress: _laserAnimation.value,
              ),
              child: AnimatedBuilder(
                animation: _laserAnimation,
                builder: (context, child) => CustomPaint(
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
                    _buildGlassIconButton(
                      icon: Icons.arrow_back_ios_new_rounded,
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/');
                        }
                      },
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Scan Barcode or QR Code',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Point camera at food packaging or QR code',
                            style: TextStyle(
                              color: Color(0xFFD1C7BD),
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Torch Toggle
                    _buildGlassIconButton(
                      icon: _isFlashOn
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,
                      iconColor:
                          _isFlashOn ? const Color(0xFFFBBF24) : Colors.white,
                      onTap: () async {
                        try {
                          await _controller.toggleTorch();
                          setState(() => _isFlashOn = !_isFlashOn);
                        } catch (_) {}
                      },
                    ),
                    const SizedBox(width: 10),
                    // Switch Camera
                    _buildGlassIconButton(
                      icon: Icons.flip_camera_ios_rounded,
                      onTap: () async {
                        try {
                          await _controller.switchCamera();
                        } catch (_) {}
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
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1714).withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFF3D2F27),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Quick testing header
                    Row(
                      children: [
                        const Icon(
                          Icons.touch_app_rounded,
                          size: 16,
                          color: Color(0xFF8F5BFF),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'QUICK TEST BARCODES',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: Color(0xFFB8A79B),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Tap to test',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFB8A79B).withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Chips Carousel
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _sampleBarcodes.map((sample) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: InkWell(
                              onTap: () =>
                                  _handleBarcodeDetected(sample['code']!),
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF29201B),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFF3D2F27),
                                  ),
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
                                      style: const TextStyle(
                                        color: Color(0xFFFAF4EE),
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Manual entry button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _showManualEntryDialog,
                        icon: const Icon(Icons.keyboard_rounded, size: 18),
                        label: const Text(
                          'Enter Barcode Manually',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF8F5BFF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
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

  Widget _buildGlassIconButton({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
  }) =>
      GestureDetector(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onTap();
        },
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.15),
              width: 1,
            ),
          ),
          child: Icon(icon, color: iconColor, size: 20),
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
                  color: const Color(0xFF8F5BFF).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF8F5BFF).withValues(alpha: 0.4),
                  ),
                ),
                child: const Icon(
                  Icons.qr_code_scanner_rounded,
                  size: 36,
                  color: Color(0xFF8F5BFF),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Ready to Scan',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _cameraErrorMessage != null
                    ? 'Camera hardware is not available on iOS Simulator.\nUse the sample barcode buttons below or enter any barcode manually!'
                    : 'Point your camera at any packaged food barcode to instantly pull nutritional data.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFFB8A79B),
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      );
}

// ─────────────────────────────────────────────
//  Scanner Reticle & Animated Laser Painter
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

    // 1. Dim background cutout
    final backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final cutoutPath = Path()
      ..addRRect(RRect.fromRectAndRadius(scanRect, const Radius.circular(20)));

    final overlayPath =
        Path.combine(PathOperation.difference, backgroundPath, cutoutPath);
    final overlayPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.58)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, overlayPaint);

    // 2. Corner brackets
    final cornerPaint = Paint()
      ..color = const Color(0xFF8F5BFF)
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const cornerLength = 26.0;
    const cornerRadius = 20.0;

    // Top-Left
    canvas.drawPath(
      Path()
        ..moveTo(scanRect.left, scanRect.top + cornerLength)
        ..lineTo(scanRect.left, scanRect.top + cornerRadius)
        ..arcToPoint(
          Offset(scanRect.left + cornerRadius, scanRect.top),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(scanRect.left + cornerLength, scanRect.top),
      cornerPaint,
    );

    // Top-Right
    canvas.drawPath(
      Path()
        ..moveTo(scanRect.right - cornerLength, scanRect.top)
        ..lineTo(scanRect.right - cornerRadius, scanRect.top)
        ..arcToPoint(
          Offset(scanRect.right, scanRect.top + cornerRadius),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(scanRect.right, scanRect.top + cornerLength),
      cornerPaint,
    );

    // Bottom-Left
    canvas.drawPath(
      Path()
        ..moveTo(scanRect.left, scanRect.bottom - cornerLength)
        ..lineTo(scanRect.left, scanRect.bottom - cornerRadius)
        ..arcToPoint(
          Offset(scanRect.left + cornerRadius, scanRect.bottom),
          radius: const Radius.circular(cornerRadius),
        )
        ..lineTo(scanRect.left + cornerLength, scanRect.bottom),
      cornerPaint,
    );

    // Bottom-Right
    canvas.drawPath(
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

    // 3. Animated Laser Beam
    final laserY = scanRect.top + (scanRect.height * laserProgress);
    final laserRect = Rect.fromLTWH(
      scanRect.left + 8,
      laserY - 1.5,
      scanRect.width - 16,
      3,
    );

    final laserGlowPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          Colors.transparent,
          Color(0xFF8F5BFF),
          Color(0xFFC084FC),
          Color(0xFF8F5BFF),
          Colors.transparent,
        ],
        stops: [0.0, 0.25, 0.5, 0.75, 1.0],
      ).createShader(laserRect)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(scanRect.left + 8, laserY),
      Offset(scanRect.right - 8, laserY),
      laserGlowPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) =>
      oldDelegate.laserProgress != laserProgress ||
      oldDelegate.scanAreaSize != scanAreaSize;
}
