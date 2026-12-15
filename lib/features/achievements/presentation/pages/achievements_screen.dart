import 'dart:async';

import 'package:fitfuel_ai/core/di/service_locator.dart';
import 'package:fitfuel_ai/core/domain/entities/leaderboard_entry.dart';
import 'package:fitfuel_ai/core/theme/cf_tokens.dart';
import 'package:fitfuel_ai/core/utils/xp_engine.dart';
import 'package:fitfuel_ai/shared/widgets/cf_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../bloc/achievements_bloc.dart';

enum _BadgeFilter {
  all('All'),
  unlocked('Unlocked'),
  inProgress('In Progress'),
  locked('Locked');

  const _BadgeFilter(this.label);
  final String label;
}

class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});

  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  late final AchievementsBloc _bloc;

  /// Anchors the header's "Leaderboard" affordance to the ranking block.
  final GlobalKey _leaderboardKey = GlobalKey();

  /// How many badges the gallery shows before "VIEW ALL" expands it.
  static const int _badgePreviewCount = 9;

  /// The gallery previews the top rows and expands on request.
  bool _showAllBadges = false;

  /// Active filter tab for badges gallery.
  _BadgeFilter _activeFilter = _BadgeFilter.all;

  @override
  void initState() {
    super.initState();
    _bloc = sl<AchievementsBloc>();
    _load();
  }

  /// `sync` is idempotent — the ledger dedupes per day and one-off awards are
  /// filtered against what is already stored — so re-running it on retry is
  /// safe and never double-credits.
  void _load() {
    final userId = Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      _bloc.add(LoadGamification(userId));
    }
  }

  void _scrollToLeaderboard() {
    final target = _leaderboardKey.currentContext;
    if (target == null) {
      return;
    }
    unawaited(
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      ),
    );
  }

  /// Unlocked badges first (most recent first), then the locked ones closest to
  /// unlocking, so the preview grid always shows the rows that matter.
  List<BadgeProgress> _visibleBadges(GamificationSummary summary) {
    var badges = List<BadgeProgress>.of(summary.badges);

    switch (_activeFilter) {
      case _BadgeFilter.all:
        break;
      case _BadgeFilter.unlocked:
        badges = badges.where((badge) => badge.unlocked).toList();
      case _BadgeFilter.inProgress:
        badges = badges
            .where((badge) => !badge.unlocked && badge.progress > 0)
            .toList();
      case _BadgeFilter.locked:
        badges = badges.where((badge) => !badge.unlocked).toList();
    }

    badges.sort((a, b) {
      if (a.unlocked != b.unlocked) {
        return a.unlocked ? -1 : 1;
      }
      if (a.unlocked) {
        final aAt = a.unlockedAt;
        final bAt = b.unlockedAt;
        if (aAt == null && bAt == null) {
          return 0;
        }
        if (aAt == null) {
          return -1;
        }
        if (bAt == null) {
          return 1;
        }
        return bAt.compareTo(aAt);
      }
      return b.ratio.compareTo(a.ratio);
    });

    if (_activeFilter == _BadgeFilter.all && !_showAllBadges) {
      return badges.take(_badgePreviewCount).toList(growable: false);
    }
    return badges;
  }

  void _showBadgeDetailModal(BadgeProgress badge) {
    unawaited(HapticFeedback.lightImpact());
    final definition = badge.badge;

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) {
          final c = ctx.cf;
          return Container(
            padding: const EdgeInsets.fromLTRB(CF.pagePad, 6, CF.pagePad, 28),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(
                top: BorderSide(color: c.border),
                left: BorderSide(color: c.border),
                right: BorderSide(color: c.border),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CFSheetHandle(),
                const SizedBox(height: 8),
                CFIconBadge(
                  icon: definition.icon,
                  color: badge.unlocked ? definition.color : c.textFaint,
                  size: 72,
                ),
                const SizedBox(height: 16),
                Text(
                  definition.title.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: CFType.display(26, color: c.text),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    CFTag(
                      definition.rarity.label,
                      color: definition.color.withValues(alpha: 0.18),
                      textColor: definition.color,
                    ),
                    CFTag(
                      definition.category.label,
                      color: c.surfaceAlt,
                      textColor: c.textMuted,
                    ),
                    CFTag('+${definition.rarity.xpReward} XP'),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  definition.description,
                  textAlign: TextAlign.center,
                  style: CFType.body(13.5, color: c.textMuted),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: c.tile(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            badge.unlocked
                                ? Icons.check_circle_rounded
                                : Icons.lock_clock_rounded,
                            size: 18,
                            color: badge.unlocked ? CF.success : c.accentText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              badge.unlocked
                                  ? 'Achievement Unlocked'
                                  : 'Progress: ${badge.progress} / ${definition.target}',
                              style: CFType.title(13.5, color: c.text),
                            ),
                          ),
                          Text(
                            '${(badge.ratio * 100).round()}%',
                            style: CFType.number(
                              20,
                              color: badge.unlocked ? CF.success : c.accentText,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      CFBar(
                        value: badge.ratio,
                        color: badge.unlocked ? CF.success : CF.volt,
                        height: 8,
                      ),
                      const SizedBox(height: 10),
                      if (badge.unlocked && badge.unlockedAt != null)
                        Text(
                          'EARNED ON ${DateFormat.yMMMd().format(badge.unlockedAt!).toUpperCase()}',
                          textAlign: TextAlign.center,
                          style: CFType.label(color: c.textMuted, size: 10),
                        )
                      else if (!badge.unlocked)
                        Text(
                          '${(definition.target - badge.progress).clamp(0, definition.target)} MORE TO UNLOCK',
                          textAlign: TextAlign.center,
                          style: CFType.label(color: c.textMuted, size: 10),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                CFButton(
                  label: 'CLOSE',
                  height: 52,
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<AchievementsBloc, AchievementsState>(
        builder: (context, state) {
          if (state is AchievementsLoading) {
            return Scaffold(
              backgroundColor: c.bg,
              body: const SafeArea(
                child: Center(
                  child: CircularProgressIndicator(color: CF.volt),
                ),
              ),
            );
          }

          if (state is AchievementsError) {
            return Scaffold(
              backgroundColor: c.bg,
              body: SafeArea(
                child: Column(
                  children: [
                    CFScreenHeader(
                      title: 'ACHIEVEMENTS',
                      subtitle: 'XP & BADGES',
                      onBack: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: Center(
                        child: CFEmptyState(
                          icon: Icons.cloud_off_rounded,
                          title: 'COULD NOT LOAD PROGRESS',
                          message: state.message,
                          action: 'TRY AGAIN',
                          onAction: _load,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final loaded = state is AchievementsLoaded ? state : null;
          final summary = loaded?.summary ?? GamificationSummary.empty;
          final badges = _visibleBadges(summary);
          final inProgressCount = summary.badges
              .where((badge) => !badge.unlocked && badge.progress > 0)
              .length;
          final lockedCount =
              summary.badges.where((badge) => !badge.unlocked).length;

          return Scaffold(
            backgroundColor: c.bg,
            body: SafeArea(
              child: Column(
                children: [
                  CFScreenHeader(
                    title: 'ACHIEVEMENTS',
                    subtitle: 'XP & BADGES',
                    onBack: () => Navigator.of(context).maybePop(),
                    actions: [
                      CFIconButton(
                        icon: Icons.leaderboard_rounded,
                        onTap: _scrollToLeaderboard,
                        iconColor: c.accentText,
                      ),
                    ],
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      color: CF.onVolt,
                      backgroundColor: CF.volt,
                      onRefresh: () async => _load(),
                      child: SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(
                          CF.pagePad,
                          4,
                          CF.pagePad,
                          32,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (loaded != null && loaded.hasRewards) ...[
                              _RewardBanner(
                                xpAwarded: loaded.xpAwarded,
                                badges: loaded.newlyUnlocked,
                              ),
                              const SizedBox(height: CF.gap),
                            ],

                            // ── Athletic Level & XP Hero Card ──
                            _LevelProgressCard(summary: summary),
                            const SizedBox(height: CF.gap),

                            // ── Streak & Weekly XP Stats Row ──
                            Row(
                              children: [
                                Expanded(
                                  child: _StatCard(
                                    icon: Icons.local_fire_department_rounded,
                                    iconColor: CF.streak,
                                    value: '${summary.streakDays}',
                                    unit: 'd',
                                    valueColor: CF.streak,
                                    label: 'DAY STREAK',
                                  ),
                                ),
                                const SizedBox(width: CF.gap),
                                Expanded(
                                  child: _StatCard(
                                    icon: Icons.bolt_rounded,
                                    iconColor: CF.xp,
                                    value: _formatXp(summary.weeklyXp),
                                    label: 'WEEKLY XP',
                                    badge: (loaded?.xpAwarded ?? 0) > 0
                                        ? '+${loaded!.xpAwarded}'
                                        : null,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: CF.gap),

                            // ── Recent Achievement ──
                            _RecentAchievementCard(
                              badge: summary.mostRecentUnlocked,
                              onTap: _showBadgeDetailModal,
                            ),

                            const SizedBox(height: 26),

                            // ── Badges Gallery ──
                            CFSectionHeader(
                              'BADGES GALLERY',
                              action:
                                  '${summary.unlockedCount}/${summary.totalBadgeCount} UNLOCKED',
                              onAction: _scrollToLeaderboard,
                            ),

                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                children: [
                                  CFChip(
                                    label: 'All (${summary.totalBadgeCount})',
                                    selected:
                                        _activeFilter == _BadgeFilter.all,
                                    onTap: () => setState(
                                      () => _activeFilter = _BadgeFilter.all,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  CFChip(
                                    label:
                                        'Unlocked (${summary.unlockedCount})',
                                    selected:
                                        _activeFilter == _BadgeFilter.unlocked,
                                    onTap: () => setState(
                                      () =>
                                          _activeFilter = _BadgeFilter.unlocked,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  CFChip(
                                    label: 'In Progress ($inProgressCount)',
                                    selected: _activeFilter ==
                                        _BadgeFilter.inProgress,
                                    onTap: () => setState(
                                      () => _activeFilter =
                                          _BadgeFilter.inProgress,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  CFChip(
                                    label: 'Locked ($lockedCount)',
                                    selected:
                                        _activeFilter == _BadgeFilter.locked,
                                    onTap: () => setState(
                                      () => _activeFilter = _BadgeFilter.locked,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            if (badges.isEmpty)
                              CFCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 28,
                                ),
                                child: Center(
                                  child: Text(
                                    'No badges found for this filter.',
                                    style: CFType.body(13, color: c.textMuted),
                                  ),
                                ),
                              )
                            else
                              GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: badges.length,
                                gridDelegate:
                                    const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 3,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 0.74,
                                ),
                                itemBuilder: (context, index) => _BadgeCard(
                                  badge: badges[index],
                                  onTap: () =>
                                      _showBadgeDetailModal(badges[index]),
                                ),
                              ),

                            if (_activeFilter == _BadgeFilter.all &&
                                summary.totalBadgeCount >
                                    _badgePreviewCount) ...[
                              const SizedBox(height: 14),
                              CFButton(
                                label: _showAllBadges
                                    ? 'SHOW LESS'
                                    : 'VIEW ALL ${summary.totalBadgeCount} ACHIEVEMENTS',
                                variant: CFButtonVariant.outline,
                                height: 48,
                                onPressed: () => setState(
                                  () => _showAllBadges = !_showAllBadges,
                                ),
                              ),
                            ],

                            const SizedBox(height: 14),

                            // ── Next Milestone ──
                            _MilestoneCard(
                              badge: summary.nextMilestone,
                              onTap: _showBadgeDetailModal,
                            ),

                            const SizedBox(height: 28),

                            // ── Leaderboard ──
                            _LeaderboardSection(
                              key: _leaderboardKey,
                              entries: loaded?.leaderboard ??
                                  const <LeaderboardEntry>[],
                              scope: loaded?.leaderboardScope ??
                                  LeaderboardScope.global,
                              loading: loaded?.leaderboardLoading ?? false,
                              error: loaded?.leaderboardError,
                              onScopeChanged: (scope) {
                                unawaited(HapticFeedback.selectionClick());
                                _bloc.add(LoadLeaderboard(scope: scope));
                              },
                              onRetry: () => _bloc.add(
                                LoadLeaderboard(
                                  scope: loaded?.leaderboardScope ??
                                      LeaderboardScope.global,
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
            ),
          );
        },
      ),
    );
  }
}

class _LevelProgressCard extends StatelessWidget {
  const _LevelProgressCard({required this.summary});

  final GamificationSummary summary;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.all(20),
      borderColor: CF.volt.withValues(alpha: c.isDark ? 0.35 : 0.6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CFLabel('ATHLETE LEVEL', size: 10),
              const Spacer(),
              CFTag('${summary.tier} RANK'),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              CFRing(
                value: summary.levelProgress,
                size: 92,
                stroke: 9,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${summary.level}',
                      style: CFType.number(36, color: c.text),
                    ),
                    CFLabel('LVL', color: c.accentText, size: 9),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const CFLabel('CURRENT XP', size: 10),
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _formatXp(summary.xpTotal),
                              style: CFType.number(38, color: c.text),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          summary.isMaxLevel
                              ? 'MAX'
                              : '/ ${_formatXp(summary.xpTotal + summary.xpToNextLevel)}',
                          style: CFType.title(
                            13,
                            color: c.textMuted,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: CFBar(
                            value: summary.levelProgress,
                            height: 9,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          '${(summary.levelProgress * 100).round()}%',
                          style: CFType.number(18, color: c.accentText),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: c.tile(radius: 12),
            child: Text(
              summary.isMaxLevel
                  ? 'Top level reached • ${summary.tier} tier'
                  : '${summary.xpToNextLevel} XP to Level ${summary.level + 1} • Keep logging meals!',
              textAlign: TextAlign.center,
              style: CFType.body(
                12,
                color: c.textMuted,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    this.unit,
    this.valueColor,
    this.badge,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final String? unit;
  final Color? valueColor;
  final String? badge;

  @override
  Widget build(BuildContext context) => CFCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CFIconBadge(icon: icon, color: iconColor, size: 36),
                const Spacer(),
                if (badge != null) CFTag(badge!),
              ],
            ),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: CFStat(
                value: value,
                unit: unit,
                label: label,
                color: valueColor,
                size: 34,
              ),
            ),
          ],
        ),
      );
}

class _RecentAchievementCard extends StatelessWidget {
  const _RecentAchievementCard({
    required this.badge,
    required this.onTap,
  });

  final BadgeProgress? badge;
  final ValueChanged<BadgeProgress> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final definition = badge?.badge;

    return CFCard(
      onTap: badge == null ? null : () => onTap(badge!),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CFIconBadge(
            icon: definition?.icon ?? Icons.workspace_premium_rounded,
            color: definition?.color ?? c.textFaint,
            size: 48,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CFLabel('RECENT ACHIEVEMENT', color: c.accentText, size: 10),
                const SizedBox(height: 3),
                Text(
                  definition?.title ?? 'No badges yet',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.title(15, color: c.text),
                ),
                const SizedBox(height: 2),
                Text(
                  definition?.description ??
                      'Log meals, drink water or chat with coach to start earning badges.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.body(12, color: c.textMuted),
                ),
              ],
            ),
          ),
          if (badge != null) ...[
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, size: 20, color: c.textFaint),
          ],
        ],
      ),
    );
  }
}

class _BadgeCard extends StatelessWidget {
  const _BadgeCard({
    required this.badge,
    required this.onTap,
  });

  final BadgeProgress badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final definition = badge.badge;
    final unlocked = badge.unlocked;
    final color = definition.color;

    return CFCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      radius: CF.rTile,
      borderColor: unlocked ? color.withValues(alpha: 0.5) : c.border,
      color: unlocked ? c.surface : c.surfaceAlt.withValues(alpha: 0.65),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: unlocked
                  ? color.withValues(alpha: c.isDark ? 0.2 : 0.14)
                  : c.surfaceHigh,
              shape: BoxShape.circle,
            ),
            child: Icon(
              definition.icon,
              color: unlocked ? color : c.textFaint,
              size: 21,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            definition.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: CFType.title(
              11,
              color: unlocked ? c.text : c.textMuted,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (unlocked)
            Text(
              definition.rarity.label.toUpperCase(),
              style: CFType.label(
                color: color,
                size: 8.5,
                weight: FontWeight.w800,
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: CFBar(
                value: badge.ratio,
                color: CF.volt,
                height: 4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${badge.progress}/${definition.target}',
              style: CFType.label(
                color: c.textFaint,
                size: 9,
                weight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  const _MilestoneCard({
    required this.badge,
    required this.onTap,
  });

  final BadgeProgress? badge;
  final ValueChanged<BadgeProgress> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final definition = badge?.badge;
    final target = definition?.target;

    return CFCard(
      onTap: badge == null ? null : () => onTap(badge!),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CFIconBadge(
            icon: definition?.icon ?? Icons.emoji_events_rounded,
            color: definition?.color ?? CF.volt,
            size: 44,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CFLabel('NEXT MILESTONE', size: 10),
                const SizedBox(height: 2),
                Text(
                  definition?.title ?? 'Every badge unlocked',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.title(14.5, color: c.text),
                ),
                const SizedBox(height: 8),
                CFBar(
                  value: badge?.ratio ?? 1,
                  height: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            badge == null || target == null
                ? 'DONE'
                : '${badge!.progress}/$target',
            style: CFType.number(18, color: c.accentText),
          ),
          if (badge != null) ...[
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 18, color: c.textFaint),
          ],
        ],
      ),
    );
  }
}

class _RewardBanner extends StatelessWidget {
  const _RewardBanner({
    required this.xpAwarded,
    required this.badges,
  });

  final int xpAwarded;
  final List<BadgeProgress> badges;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final titles = badges.map((badge) => badge.badge.title).join(', ');

    return CFCard(
      padding: const EdgeInsets.all(16),
      color: c.isDark
          ? CF.volt.withValues(alpha: 0.1)
          : CF.volt.withValues(alpha: 0.18),
      borderColor: CF.volt,
      child: Row(
        children: [
          const CFIconBadge(
            icon: Icons.celebration_rounded,
            size: 40,
            solid: true,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  xpAwarded > 0
                      ? '+${_formatXp(xpAwarded)} XP EARNED'
                      : 'NEW BADGE UNLOCKED',
                  style: CFType.display(18, color: c.text),
                ),
                const SizedBox(height: 2),
                Text(
                  badges.isEmpty
                      ? 'Already counted in your level, streak and badges below.'
                      : 'Unlocked $titles.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.body(12, color: c.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardSection extends StatelessWidget {
  const _LeaderboardSection({
    required this.entries,
    required this.scope,
    required this.loading,
    required this.onScopeChanged,
    required this.onRetry,
    this.error,
    super.key,
  });

  final List<LeaderboardEntry> entries;
  final LeaderboardScope scope;
  final bool loading;
  final String? error;
  final ValueChanged<LeaderboardScope> onScopeChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: CFSectionHeader(
                'LEADERBOARD',
                padding: EdgeInsets.only(bottom: 12),
              ),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: CF.volt,
                  ),
                ),
              ),
          ],
        ),
        Row(
          children: [
            for (final value in LeaderboardScope.values) ...[
              Expanded(
                child: _ScopeChip(
                  scope: value,
                  selected: value == scope,
                  onTap: () => onScopeChanged(value),
                ),
              ),
              if (value != LeaderboardScope.values.last)
                const SizedBox(width: 8),
            ],
          ],
        ),
        if (scope.isPlaceholder) ...[
          const SizedBox(height: 8),
          Text(
            'Friend rankings ship with social features — showing the all-time board.',
            style: CFType.body(11.5, color: c.textMuted),
          ),
        ],
        const SizedBox(height: 12),
        if (error != null)
          _LeaderboardMessage(
            icon: Icons.cloud_off_rounded,
            message: error!,
            onRetry: onRetry,
          )
        else if (entries.isEmpty)
          _LeaderboardMessage(
            icon: Icons.hourglass_empty_rounded,
            message: loading
                ? 'Loading the ranking…'
                : 'Nobody is ranked yet — log activity to claim first place.',
          )
        else
          CFCard(
            padding: EdgeInsets.zero,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(CF.rCard - 1),
              child: Column(
                children: [
                  for (var index = 0; index < entries.length; index++) ...[
                    if (index > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        indent: 14,
                        endIndent: 14,
                        color: c.borderSubtle,
                      ),
                    _LeaderboardRow(entry: entries[index]),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.scope,
    required this.selected,
    required this.onTap,
  });

  final LeaderboardScope scope;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? CF.volt : c.surface,
          borderRadius: BorderRadius.circular(CF.rPill),
          border: Border.all(color: selected ? CF.volt : c.border),
        ),
        child: Center(
          child: Text(
            scope.label.toUpperCase(),
            style: CFType.label(
              color: selected ? CF.onVolt : c.textMuted,
              size: 11,
              weight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.entry});

  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final highlight = entry.isMe;

    return Container(
      color: highlight
          ? CF.volt.withValues(alpha: c.isDark ? 0.1 : 0.16)
          : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          SizedBox(width: 26, child: _RankBadge(rank: entry.rank)),
          const SizedBox(width: 8),
          _Avatar(entry: entry),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CFType.title(14, color: c.text),
                      ),
                    ),
                    if (highlight) ...[
                      const SizedBox(width: 6),
                      const CFTag('YOU'),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Level ${entry.level} • ${entry.tier} • ${entry.streakDays}d streak',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CFType.body(11.5, color: c.textMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatXp(entry.xp),
                style: CFType.number(19, color: c.accentText),
              ),
              CFLabel('XP', color: c.textFaint, size: 9),
            ],
          ),
        ],
      ),
    );
  }
}

class _RankBadge extends StatelessWidget {
  const _RankBadge({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final color = switch (rank) {
      1 => CF.xp,
      2 => const Color(0xFFB4BAC6),
      3 => CF.streak,
      _ => c.textFaint,
    };

    return Text(
      '$rank',
      textAlign: TextAlign.center,
      style: CFType.number(rank <= 3 ? 22 : 17, color: color),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.entry});

  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final url = entry.avatarUrl;
    final initials = Text(
      entry.initials,
      style: CFType.title(12.5, color: c.accentText, weight: FontWeight.w800),
    );

    return Container(
      width: 38,
      height: 38,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        shape: BoxShape.circle,
        border: Border.all(color: c.border),
      ),
      child: url == null
          ? initials
          : Image.network(
              url,
              width: 38,
              height: 38,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => initials,
            ),
    );
  }
}

class _LeaderboardMessage extends StatelessWidget {
  const _LeaderboardMessage({
    required this.icon,
    required this.message,
    this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return CFCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: c.textMuted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: CFType.body(12.5, color: c.textMuted),
            ),
          ),
          if (onRetry != null)
            CFButton(
              label: 'RETRY',
              variant: CFButtonVariant.ghost,
              expanded: false,
              height: 36,
              onPressed: onRetry,
            ),
        ],
      ),
    );
  }
}

String _formatXp(int value) => NumberFormat.decimalPattern().format(value);
