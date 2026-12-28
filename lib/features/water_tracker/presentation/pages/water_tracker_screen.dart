import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/di/service_locator.dart';
import '../../../../core/domain/entities/water_entry_entity.dart';
import '../../../../core/services/home_data_cache.dart';
import '../../../../core/services/water_goal_resolver.dart';
import '../../../../core/services/water_sfx_service.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../bloc/water_tracker_bloc.dart';

class WaterTrackerScreen extends StatefulWidget {
  const WaterTrackerScreen({super.key});

  @override
  State<WaterTrackerScreen> createState() => _WaterTrackerScreenState();
}

class _WaterTrackerScreenState extends State<WaterTrackerScreen> {
  late final WaterTrackerBloc _bloc;

  int waterGoal = WaterGoalResolver.defaultWaterMl;
  int _cachedIntake = 0;
  bool _isSubtract = false;
  bool _goalReady = false;
  int _tipIndex = 0;

  static const List<String> _hydrationTips = [
    'Drinking water before meals aids digestion and optimizes metabolism.',
    'Staying properly hydrated boosts focus, mood, and daily physical stamina.',
    'Replenish an additional 400–600ml of fluids after intense workout sessions.',
    'Cellular hydration helps keep your skin clear and joints well lubricated.',
    'Room temperature water is absorbed faster during active recovery periods.',
  ];

  @override
  void initState() {
    super.initState();
    _bloc = sl<WaterTrackerBloc>();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      final cached = HomeDataCache.getCached(userId);
      if (cached != null) {
        _cachedIntake = cached.consumedWaterMl;
        if (cached.targetWaterMl > 0) {
          waterGoal = cached.targetWaterMl;
        }
        _goalReady = true;
      }
      _loadWaterGoal(userId);
      _bloc.add(
        LoadWaterData(userId, DateTime.now(), initialTotalMl: _cachedIntake),
      );
    }
  }

  Future<void> _loadWaterGoal(String userId) async {
    final goal = await WaterGoalResolver.resolve(userId);
    if (!mounted) {
      return;
    }
    setState(() {
      waterGoal = goal;
      _goalReady = true;
    });
  }

  void _playSfxForDelta(int signedDelta) {
    if (signedDelta > 0) {
      final crossedGoal = _goalReady &&
          waterGoal > 0 &&
          _cachedIntake < waterGoal &&
          (_cachedIntake + signedDelta) >= waterGoal;
      if (crossedGoal) {
        WaterSfxService.instance.playGoal();
      } else {
        WaterSfxService.instance.playFill();
      }
    } else if (signedDelta < 0) {
      WaterSfxService.instance.playRemove();
    }
  }

  void _logWater(int amount) {
    HapticFeedback.lightImpact();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      final signed = _isSubtract ? -amount : amount;
      _playSfxForDelta(signed);
      _bloc.add(AddWaterLog(userId, signed, DateTime.now()));
    }
  }

  void _logSignedWater(int signedAmount) {
    HapticFeedback.lightImpact();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      _playSfxForDelta(signedAmount);
      _bloc.add(AddWaterLog(userId, signedAmount, DateTime.now()));
    }
  }

  void _deleteEntry(String entryId) {
    HapticFeedback.mediumImpact();
    WaterSfxService.instance.playRemove();
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      _bloc.add(DeleteWaterEntry(entryId, userId, DateTime.now()));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Water log removed ✓'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _showWaterEntryDialog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => WaterEntryBottomSheet(
        initialSubtract: _isSubtract,
        onWaterAdded: (amount, {required isSubtract}) {
          final userId = Supabase.instance.client.auth.currentUser?.id;
          if (userId != null) {
            final signed = isSubtract ? -amount : amount;
            _playSfxForDelta(signed);
            _bloc.add(AddWaterLog(userId, signed, DateTime.now()));
          }
          Navigator.pop(context);
        },
      ),
    );
  }

  void _showGoalInfoDialog() {
    final c = context.cf;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CF.rCard),
          side: BorderSide(color: c.border),
        ),
        title: Row(
          children: [
            const CFIconBadge(
              icon: Icons.water_drop_rounded,
              color: CF.water,
              size: 38,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'HYDRATION TARGET',
                style: CFType.display(22, color: c.text),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: c.tile(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$waterGoal',
                    style: CFType.number(32, color: CF.water),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'ml / day',
                    style: CFType.title(13, color: c.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Calculated based on your body weight, climate, and daily activity. '
              'Health guidelines recommend 30–35 ml of water per kg of body mass.',
              style: CFType.body(13, color: c.textMuted, height: 1.45),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: CFButton(
              label: 'GOT IT',
              height: 46,
              onPressed: () => Navigator.pop(ctx),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return BlocProvider.value(
      value: _bloc,
      child: BlocListener<WaterTrackerBloc, WaterTrackerState>(
        listener: (context, state) {
          if (state is WaterTrackerError) {
            AppErrorFormatter.showFloatingSnackBar(
              context,
              error: state.message,
              onRetry: () {
                final userId = Supabase.instance.client.auth.currentUser?.id;
                if (userId != null) {
                  _bloc.add(
                    LoadWaterData(
                      userId,
                      DateTime.now(),
                      initialTotalMl: _cachedIntake,
                    ),
                  );
                }
              },
            );
          }
        },
        child: Scaffold(
          backgroundColor: c.bg,
          body: SafeArea(
            child: Column(
              children: [
                CFScreenHeader(
                  title: 'HYDRATION',
                  subtitle: 'DAILY WATER',
                  actions: [
                    CFIconButton(
                      icon: Icons.info_outline_rounded,
                      onTap: _showGoalInfoDialog,
                    ),
                  ],
                ),
                Expanded(
                  child: BlocBuilder<WaterTrackerBloc, WaterTrackerState>(
                    builder: (context, state) {
                      var waterIntake = _cachedIntake;
                      var entries = <WaterEntryEntity>[];

                      if (state is WaterDataLoaded) {
                        waterIntake = state.totalMl;
                        _cachedIntake = state.totalMl;
                        entries = state.entries;
                      }

                      final progress = _goalReady && waterGoal > 0
                          ? (waterIntake / waterGoal).clamp(0.0, 1.0)
                          : 0.0;
                      final percent = _goalReady && waterGoal > 0
                          ? ((waterIntake / waterGoal) * 100).clamp(0.0, 999.0)
                          : 0.0;
                      final remaining = (waterGoal - waterIntake).clamp(0, 99999);

                      return ListView(
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(
                          CF.pagePad,
                          4,
                          CF.pagePad,
                          32,
                        ),
                        children: [
                          // ── A. Athletic Yazio-Style Water Glasses Hero Card ──
                          _HydrationHeroCard(
                            progress: progress,
                            percent: percent,
                            waterIntake: waterIntake,
                            waterGoal: waterGoal,
                            remaining: remaining,
                            goalReady: _goalReady,
                            onAddGlass: () => _logSignedWater(250),
                            onRemoveGlass: () => _logSignedWater(-250),
                          ),
                          const SizedBox(height: 16),

                          // ── B. Mode Toggle (Add vs Remove) ──
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: c.surfaceAlt,
                              borderRadius: BorderRadius.circular(CF.rTile),
                              border: Border.all(color: c.border),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _ModeButton(
                                    icon: Icons.add_rounded,
                                    label: 'ADD INTAKE',
                                    selected: !_isSubtract,
                                    activeColor: CF.volt,
                                    activeForeground: CF.onVolt,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _isSubtract = false);
                                    },
                                  ),
                                ),
                                Expanded(
                                  child: _ModeButton(
                                    icon: Icons.remove_rounded,
                                    label: 'REMOVE INTAKE',
                                    selected: _isSubtract,
                                    activeColor: CF.error,
                                    activeForeground: Colors.white,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _isSubtract = true);
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // ── C. Quick Presets Header ──
                          CFSectionHeader(
                            _isSubtract ? 'DEDUCT LOG' : 'QUICK LOG',
                            action: _isSubtract ? 'Custom Remove' : 'Custom Amount',
                            onAction: _showWaterEntryDialog,
                          ),

                          // ── D. 4 Quick Vessel Tiles ──
                          Row(
                            children: [
                              Expanded(
                                child: _QuickVesselTile(
                                  amount: 250,
                                  label: 'Glass',
                                  icon: Icons.local_drink_rounded,
                                  isSubtract: _isSubtract,
                                  onTap: () => _logWater(250),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _QuickVesselTile(
                                  amount: 500,
                                  label: 'Bottle',
                                  icon: Icons.water_rounded,
                                  isSubtract: _isSubtract,
                                  onTap: () => _logWater(500),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _QuickVesselTile(
                                  amount: 750,
                                  label: 'Flask',
                                  icon: Icons.sports_bar_rounded,
                                  isSubtract: _isSubtract,
                                  onTap: () => _logWater(750),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _QuickVesselTile(
                                  amount: 1000,
                                  label: 'Jug',
                                  icon: Icons.opacity_rounded,
                                  isSubtract: _isSubtract,
                                  onTap: () => _logWater(1000),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 26),

                          // ── E. Today's History Log ──
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const Expanded(
                                child: CFSectionHeader(
                                  "TODAY'S LOGS",
                                  padding: EdgeInsets.only(bottom: 12),
                                ),
                              ),
                              if (entries.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: CFTag(
                                    '${entries.length} ${entries.length == 1 ? 'ENTRY' : 'ENTRIES'}',
                                    color: c.surfaceAlt,
                                    textColor: c.textMuted,
                                  ),
                                ),
                            ],
                          ),

                          if (state is WaterTrackerLoading && entries.isEmpty)
                            _buildSkeleton(c)
                          else if (entries.isEmpty)
                            const CFCard(
                              padding: EdgeInsets.zero,
                              child: CFEmptyState(
                                icon: Icons.water_drop_rounded,
                                title: 'NO WATER LOGGED',
                                message:
                                    'Tap any quick vessel above to log your first drink today.',
                              ),
                            )
                          else
                            _HistoryCard(
                              entries: entries,
                              onDelete: _deleteEntry,
                            ),
                          const SizedBox(height: 16),

                          // ── F. Hydration Pro-Tip ──
                          _TipCard(
                            tip: _hydrationTips[_tipIndex % _hydrationTips.length],
                            onCycleTip: () {
                              HapticFeedback.selectionClick();
                              setState(() => _tipIndex++);
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSkeleton(CFPalette c) => CFCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: List.generate(
            2,
            (index) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: c.surfaceAlt,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                  Container(
                    width: 54,
                    height: 16,
                    decoration: BoxDecoration(
                      color: c.surfaceAlt,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

// ─────────────────────────────────────────────
//  Athletic Yazio-Style Water Glasses Hero Card
// ─────────────────────────────────────────────
class _HydrationHeroCard extends StatelessWidget {
  const _HydrationHeroCard({
    required this.progress,
    required this.percent,
    required this.waterIntake,
    required this.waterGoal,
    required this.remaining,
    required this.goalReady,
    required this.onAddGlass,
    required this.onRemoveGlass,
  });

  static const int _glassMl = 250;

  final double progress;
  final double percent;
  final int waterIntake;
  final int waterGoal;
  final int remaining;
  final bool goalReady;
  final VoidCallback onAddGlass;
  final VoidCallback onRemoveGlass;

  String _formatGlassCount(double glasses) {
    final rounded = (glasses * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) {
      return '${rounded.round()}';
    }
    return rounded.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final isGoalMet = progress >= 1.0;
    final accentColor = isGoalMet ? CF.success : CF.water;

    final targetGlasses = (waterGoal / _glassMl).ceil().clamp(4, 16);
    final exactGlasses = (waterIntake / _glassMl).clamp(0.0, 40.0);
    final fullGlasses = exactGlasses.floor();
    // Show target glasses; once goal is met, keep 1 extra "+" slot like Yazio.
    final displaySlots =
        fullGlasses >= targetGlasses ? (fullGlasses + 1).clamp(targetGlasses, 20) : targetGlasses;
    final nextSlotIndex = fullGlasses;

    return CFCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top eyebrow row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              CFTag(
                isGoalMet ? 'GOAL ACHIEVED' : '$remaining ML LEFT',
                color: accentColor.withValues(alpha: 0.16),
                textColor: accentColor,
              ),
              CFLabel('1 GLASS = $_glassMl ML', color: c.textMuted),
            ],
          ),
          const SizedBox(height: 16),

          // Scoreboard header: Glasses drunk + ml summary
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _formatGlassCount(exactGlasses),
                          style: CFType.number(52, color: c.text),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '/ $targetGlasses',
                          style: CFType.number(26, color: c.textMuted),
                        ),
                        const SizedBox(width: 8),
                        CFLabel(
                          exactGlasses == 1 ? 'GLASS' : 'GLASSES',
                          color: accentColor,
                          size: 11.5,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$waterIntake ml of $waterGoal ml',
                      style: CFType.body(13, color: c.textMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: Text(
                  goalReady ? '${percent.toStringAsFixed(0)}%' : '—',
                  style: CFType.number(22, color: accentColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Linear hydration progress bar
          CFBar(value: progress, color: accentColor, height: 7),
          const SizedBox(height: 20),

          // Yazio-style interactive water glasses grid (5 per row)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: displaySlots,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 5,
              mainAxisSpacing: 12,
              crossAxisSpacing: 10,
              childAspectRatio: 0.78,
            ),
            itemBuilder: (context, index) {
              final fill = (exactGlasses - index).clamp(0.0, 1.0);
              final isFilled = fill >= 0.99;
              final isNext = index == nextSlotIndex;

              return _YazioWaterGlass(
                fill: fill,
                isNext: isNext,
                accentColor: accentColor,
                onTap: () {
                  if (isFilled) {
                    onRemoveGlass();
                  } else {
                    onAddGlass();
                  }
                },
              );
            },
          ),
          const SizedBox(height: 12),

          Center(
            child: Text(
              'Tap an empty glass to add +250ml · Tap a full glass to undo',
              textAlign: TextAlign.center,
              style: CFType.body(11.5, color: c.textFaint),
            ),
          ),
          const SizedBox(height: 16),

          // Quick Sip Action
          CFPressable(
            onTap: onAddGlass,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(CF.rTile),
                border: Border.all(color: c.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.water_drop_rounded, size: 18, color: accentColor),
                  const SizedBox(width: 8),
                  Text(
                    '+1 GLASS ($_glassMl ML)',
                    style: CFType.label(
                      color: c.text,
                      size: 12,
                      weight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Single interactive Yazio-style water glass with animated liquid fill.
class _YazioWaterGlass extends StatelessWidget {
  const _YazioWaterGlass({
    required this.fill,
    required this.isNext,
    required this.accentColor,
    required this.onTap,
  });

  final double fill;
  final bool isNext;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: fill),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        builder: (context, animatedFill, _) => Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _WaterGlassPainter(
                  fill: animatedFill,
                  waterColor: accentColor,
                  outlineColor: isNext
                      ? accentColor.withValues(alpha: 0.75)
                      : (animatedFill > 0.05
                          ? accentColor.withValues(alpha: 0.5)
                          : c.border),
                  emptyFillColor: c.surfaceAlt,
                  isDark: c.isDark,
                ),
              ),
            ),
            if (isNext && animatedFill < 0.5)
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: accentColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Draws a sleek tapered athletic drinking glass with animated liquid level.
class _WaterGlassPainter extends CustomPainter {
  _WaterGlassPainter({
    required this.fill,
    required this.waterColor,
    required this.outlineColor,
    required this.emptyFillColor,
    required this.isDark,
  });

  final double fill;
  final Color waterColor;
  final Color outlineColor;
  final Color emptyFillColor;
  final bool isDark;

  Path _buildGlassPath(Size size) {
    final w = size.width;
    final h = size.height;
    final topInset = w * 0.08;
    final bottomInset = w * 0.20;
    const topY = 4.0;
    final bottomY = h - 4.0;
    const corner = 7.0;

    return Path()
      ..moveTo(topInset, topY)
      ..lineTo(w - topInset, topY)
      ..lineTo(w - bottomInset, bottomY - corner)
      ..quadraticBezierTo(
        w - bottomInset - 1,
        bottomY,
        w - bottomInset - corner,
        bottomY,
      )
      ..lineTo(bottomInset + corner, bottomY)
      ..quadraticBezierTo(
        bottomInset + 1,
        bottomY,
        bottomInset,
        bottomY - corner,
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final glassPath = _buildGlassPath(size);

    // Subtle glass body fill
    canvas.drawPath(
      glassPath,
      Paint()
        ..color = emptyFillColor
        ..style = PaintingStyle.fill,
    );

    // Clipped liquid fill rising from bottom
    if (fill > 0.01) {
      canvas.save();
      canvas.clipPath(glassPath);

      final liquidHeight = (size.height - 8.0) * fill.clamp(0.0, 1.0);
      final liquidTop = (size.height - 4.0) - liquidHeight;

      final liquidRect = Rect.fromLTWH(
        0,
        liquidTop,
        size.width,
        size.height - liquidTop,
      );
      canvas.drawRect(
        liquidRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              waterColor.withValues(alpha: 0.86),
              waterColor,
            ],
          ).createShader(liquidRect),
      );

      // Subtle meniscus highlight on top edge of water
      canvas.drawRect(
        Rect.fromLTWH(0, liquidTop, size.width, 3.0),
        Paint()..color = Colors.white.withValues(alpha: isDark ? 0.35 : 0.45),
      );

      // Soft vertical gloss stripe on left side of glass
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            size.width * 0.24,
            liquidTop + 5,
            3.0,
            (size.height - liquidTop - 12).clamp(0.0, size.height),
          ),
          const Radius.circular(2),
        ),
        Paint()..color = Colors.white.withValues(alpha: 0.24),
      );

      canvas.restore();
    }

    // Crisp tapered glass outline
    canvas.drawPath(
      glassPath,
      Paint()
        ..color = outlineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_WaterGlassPainter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.waterColor != waterColor ||
      oldDelegate.outlineColor != outlineColor ||
      oldDelegate.emptyFillColor != emptyFillColor ||
      oldDelegate.isDark != isDark;
}

// ─────────────────────────────────────────────
//  Add / Remove Segment Mode Button
// ─────────────────────────────────────────────
class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.activeForeground,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color activeColor;
  final Color activeForeground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 17,
              color: selected ? activeForeground : c.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: CFType.label(
                color: selected ? activeForeground : c.textMuted,
                size: 11.5,
                weight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Quick Vessel Tile
// ─────────────────────────────────────────────
class _QuickVesselTile extends StatelessWidget {
  const _QuickVesselTile({
    required this.amount,
    required this.label,
    required this.icon,
    required this.isSubtract,
    required this.onTap,
  });

  final int amount;
  final String label;
  final IconData icon;
  final bool isSubtract;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final accent = isSubtract ? CF.error : CF.water;

    return CFCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      radius: CF.rTile,
      child: Column(
        children: [
          CFIconBadge(
            icon: isSubtract ? Icons.remove_rounded : icon,
            color: accent,
            size: 38,
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${isSubtract ? '-' : '+'}$amount',
              style: CFType.number(24, color: c.text),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: CFLabel('ML · $label', size: 9.5, color: c.textMuted),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  History Container Card
// ─────────────────────────────────────────────
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entries,
    required this.onDelete,
  });

  final List<WaterEntryEntity> entries;
  final void Function(String id) onDelete;

  String _vesselTitle(int amount) {
    final abs = amount.abs();
    if (abs >= 1000) {
      return 'Large Jug';
    }
    if (abs >= 750) {
      return 'Water Flask';
    }
    if (abs >= 500) {
      return 'Standard Bottle';
    }
    return 'Water Glass';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var index = 0; index < entries.length; index++) ...[
            _HistoryTile(
              entry: entries[index],
              title: _vesselTitle(entries[index].amountMl),
              onDelete: () => onDelete(entries[index].id),
            ),
            if (index != entries.length - 1)
              Divider(
                height: 1,
                thickness: 1,
                color: c.borderSubtle,
              ),
          ],
        ],
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.entry,
    required this.title,
    required this.onDelete,
  });

  final WaterEntryEntity entry;
  final String title;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final isNegative = entry.amountMl < 0;
    final accent = isNegative ? CF.error : CF.water;
    final timeStr = DateFormat.jm().format(entry.createdAt ?? entry.date);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          CFIconBadge(
            icon: isNegative ? Icons.remove_rounded : Icons.water_drop_rounded,
            color: accent,
            size: 38,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: CFType.title(14.5, color: c.text),
                ),
                const SizedBox(height: 2),
                Text(
                  timeStr,
                  style: CFType.body(12, color: c.textMuted),
                ),
              ],
            ),
          ),
          Text(
            isNegative ? '${entry.amountMl} ml' : '+${entry.amountMl} ml',
            style: CFType.number(22, color: accent),
          ),
          const SizedBox(width: 8),
          CFPressable(
            onTap: onDelete,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: c.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Hydration Pro-Tip Card
// ─────────────────────────────────────────────
class _TipCard extends StatelessWidget {
  const _TipCard({
    required this.tip,
    required this.onCycleTip,
  });

  final String tip;
  final VoidCallback onCycleTip;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      onTap: onCycleTip,
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CFIconBadge(
            icon: Icons.lightbulb_rounded,
            color: CF.water,
            size: 40,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const CFLabel('HYDRATION INSIGHT', color: CF.water),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Next tip',
                          style: CFType.body(11, color: c.textMuted),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.refresh_rounded,
                          size: 13,
                          color: c.textMuted,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  tip,
                  style: CFType.body(13, color: c.text, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Custom Water Entry Bottom Sheet
// ─────────────────────────────────────────────
class WaterEntryBottomSheet extends StatefulWidget {
  const WaterEntryBottomSheet({
    required this.onWaterAdded,
    super.key,
    this.initialSubtract = false,
  });

  final void Function(int amount, {required bool isSubtract}) onWaterAdded;
  final bool initialSubtract;

  @override
  State<WaterEntryBottomSheet> createState() => _WaterEntryBottomSheetState();
}

class _WaterEntryBottomSheetState extends State<WaterEntryBottomSheet> {
  late TextEditingController _mlController;
  int _customAmount = 250;
  late bool _isSubtract;

  @override
  void initState() {
    super.initState();
    _isSubtract = widget.initialSubtract;
    _mlController = TextEditingController(text: '250');
  }

  @override
  void dispose() {
    _mlController.dispose();
    super.dispose();
  }

  void _handleAdd() {
    final amount = int.tryParse(_mlController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid water volume'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    widget.onWaterAdded(amount, isSubtract: _isSubtract);
  }

  void _adjustAmount(int delta) {
    HapticFeedback.selectionClick();
    final current = int.tryParse(_mlController.text) ?? _customAmount;
    final next = (current + delta).clamp(50, 5000);
    setState(() {
      _customAmount = next;
      _mlController.text = '$next';
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final activeColor = _isSubtract ? CF.error : CF.water;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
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

            // Sheet Header
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isSubtract ? 'DEDUCT WATER' : 'CUSTOM WATER',
                    style: CFType.display(24, color: c.text),
                  ),
                ),
                CFIconButton(
                  icon: Icons.close_rounded,
                  size: 38,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Mode Selector
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _ModeButton(
                      icon: Icons.add_rounded,
                      label: 'ADD INTAKE',
                      selected: !_isSubtract,
                      activeColor: CF.volt,
                      activeForeground: CF.onVolt,
                      onTap: () => setState(() => _isSubtract = false),
                    ),
                  ),
                  Expanded(
                    child: _ModeButton(
                      icon: Icons.remove_rounded,
                      label: 'REMOVE INTAKE',
                      selected: _isSubtract,
                      activeColor: CF.error,
                      activeForeground: Colors.white,
                      onTap: () => setState(() => _isSubtract = true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Stepper Row
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _StepperButton(label: '−100', onTap: () => _adjustAmount(-100)),
                const SizedBox(width: 6),
                _StepperButton(label: '−50', onTap: () => _adjustAmount(-50)),
                const SizedBox(width: 14),
                Text(
                  '$_customAmount',
                  style: CFType.number(36, color: activeColor),
                ),
                const SizedBox(width: 4),
                Text(
                  'ml',
                  style: CFType.title(14, color: c.textMuted),
                ),
                const SizedBox(width: 14),
                _StepperButton(label: '+50', onTap: () => _adjustAmount(50)),
                const SizedBox(width: 6),
                _StepperButton(label: '+100', onTap: () => _adjustAmount(100)),
              ],
            ),
            const SizedBox(height: 18),

            // Quick Presets
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [100, 250, 500, 750, 1000, 1500].map((amt) {
                  final isSelected = _customAmount == amt;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: CFChip(
                      label: '${amt}ml',
                      selected: isSelected,
                      onTap: () {
                        setState(() {
                          _customAmount = amt;
                          _mlController.text = '$amt';
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 18),

            // Exact Volume Input
            TextField(
              controller: _mlController,
              keyboardType: TextInputType.number,
              onChanged: (val) {
                final amount = int.tryParse(val);
                if (amount != null) {
                  setState(() => _customAmount = amount);
                }
              },
              style: CFType.title(16, color: c.text),
              decoration: InputDecoration(
                labelText: 'Exact Volume (ml)',
                labelStyle: CFType.body(13, color: c.textMuted),
                filled: true,
                fillColor: c.surfaceAlt,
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
                  borderSide: BorderSide(color: activeColor, width: 1.8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                suffixText: 'ml',
                suffixStyle: CFType.title(14, color: c.textMuted),
              ),
            ),
            const SizedBox(height: 22),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: CFButton(
                    label: 'CANCEL',
                    variant: CFButtonVariant.outline,
                    height: 52,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CFButton(
                    label: _isSubtract ? 'DEDUCT' : 'LOG WATER',
                    variant: _isSubtract
                        ? CFButtonVariant.dark
                        : CFButtonVariant.primary,
                    height: 52,
                    onPressed: _handleAdd,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: c.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: c.border),
        ),
        child: Text(
          label,
          style: CFType.title(12, color: c.text, weight: FontWeight.w800),
        ),
      ),
    );
  }
}
