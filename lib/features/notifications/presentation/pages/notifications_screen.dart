import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/services/local_notification_service.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with TickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final AnimationController _slideController;
  late final AnimationController _pulseController;

  List<NotificationHistoryItem> _allNotifications = [];
  bool _loading = true;
  String _selectedFilter = 'all'; // 'all' or 'unread'

  List<NotificationHistoryItem> get _displayedNotifications {
    if (_selectedFilter == 'unread') {
      return _allNotifications.where((n) => !n.isRead).toList();
    }
    return _allNotifications;
  }

  int get _unreadCount => _allNotifications.where((n) => !n.isRead).length;

  @override
  void initState() {
    super.initState();

    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);

    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    final list = await LocalNotificationService.instance.getHistory();
    if (mounted) {
      setState(() {
        _allNotifications = list;
        _loading = false;
      });
      unawaited(_fadeController.forward(from: 0));
      unawaited(_slideController.forward(from: 0));
    }
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    final c = context.cf;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: CFType.title(13, color: CF.onVolt, weight: FontWeight.w700),
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: CF.volt,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CF.rTile),
          side: BorderSide(color: c.borderSubtle),
        ),
      ),
    );
  }

  Future<void> _markAllAsRead() async {
    unawaited(HapticFeedback.lightImpact());
    await LocalNotificationService.instance.markAllAsRead();
    if (mounted) {
      setState(() {
        for (final item in _allNotifications) {
          item.isRead = true;
        }
      });
      _showSnack('All notifications marked as read');
    }
  }

  Future<void> _sendTestNotification() async {
    unawaited(HapticFeedback.mediumImpact());
    await LocalNotificationService.instance.showNotification(
      title: 'Calfit AI Hydration Reminder 💧',
      body:
          'Time to drink 250ml water! Stay hydrated to keep your fitness streak on track.',
      type: NotificationType.hydration,
      payload: '/water-tracker',
    );
    await _loadNotifications();

    if (mounted) {
      _showSnack('Real local notification sent! Check your notification banner.');
    }
  }

  Future<void> _handleNotificationTap(NotificationHistoryItem item) async {
    unawaited(HapticFeedback.selectionClick());
    if (!item.isRead) {
      await LocalNotificationService.instance.markAsRead(item.id);
      if (mounted) {
        setState(() {
          item.isRead = true;
        });
      }
    }

    if (item.payload != null && item.payload!.isNotEmpty && mounted) {
      try {
        unawaited(context.push(item.payload!));
      } on Object catch (_) {}
    }
  }

  Future<void> _deleteNotification(NotificationHistoryItem item) async {
    unawaited(HapticFeedback.mediumImpact());
    await LocalNotificationService.instance.deleteNotification(item.id);
    if (mounted) {
      setState(() {
        _allNotifications.removeWhere((n) => n.id == item.id);
      });
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CFScreenHeader(
              title: 'ALERTS',
              subtitle: 'REMINDERS & NOTIFICATIONS',
              onBack: () => context.canPop() ? context.pop() : null,
              actions: [
                if (_unreadCount > 0) ...[
                  CFTag('$_unreadCount NEW'),
                  const SizedBox(width: 8),
                  CFIconButton(
                    icon: Icons.done_all_rounded,
                    onTap: _markAllAsRead,
                    iconColor: c.accentText,
                  ),
                ],
              ],
            ),

            const SizedBox(height: 8),

            // ── Filter & Test Action Row ──
            _buildFilterBar(c),

            const SizedBox(height: 14),

            // ── Notification Feed or Empty State ──
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: CF.volt),
                    )
                  : _displayedNotifications.isEmpty
                      ? Center(
                          child: SingleChildScrollView(
                            child: CFEmptyState(
                              icon: Icons.notifications_none_rounded,
                              title: _selectedFilter == 'unread'
                                  ? 'ALL CAUGHT UP'
                                  : 'NO ALERTS YET',
                              message: _selectedFilter == 'unread'
                                  ? 'You have caught up with all your daily health alerts!'
                                  : 'Your workout achievements, hydration alerts, and daily meal reminders will appear here.',
                              action: 'Send Test Notification',
                              onAction: _sendTestNotification,
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          color: CF.onVolt,
                          backgroundColor: CF.volt,
                          onRefresh: _loadNotifications,
                          child: ListView.builder(
                            padding: const EdgeInsets.fromLTRB(
                              CF.pagePad,
                              4,
                              CF.pagePad,
                              28,
                            ),
                            itemCount: _displayedNotifications.length,
                            itemBuilder: (context, index) =>
                                _buildNotificationCard(c, index),
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterBar(CFPalette c) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
        child: Row(
          children: [
            CFChip(
              label: 'All (${_allNotifications.length})',
              selected: _selectedFilter == 'all',
              onTap: () => setState(() => _selectedFilter = 'all'),
            ),
            const SizedBox(width: 8),
            CFChip(
              label: 'Unread ($_unreadCount)',
              selected: _selectedFilter == 'unread',
              onTap: () => setState(() => _selectedFilter = 'unread'),
            ),
            const Spacer(),
            CFPressable(
              onTap: _sendTestNotification,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: CF.volt,
                  borderRadius: BorderRadius.circular(CF.rPill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.bolt_rounded,
                      size: 15,
                      color: CF.onVolt,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'TEST',
                      style: CFType.label(
                        color: CF.onVolt,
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
      );

  Widget _buildNotificationCard(CFPalette c, int index) {
    final notification = _displayedNotifications[index];
    final delay = (index * 0.05).clamp(0.0, 0.35);
    final isUnread = !notification.isRead;

    return Padding(
      padding: const EdgeInsets.only(bottom: CF.gap),
      child: Dismissible(
        key: Key(notification.id),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => _deleteNotification(notification),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 22),
          decoration: BoxDecoration(
            color: CF.error,
            borderRadius: BorderRadius.circular(CF.rCard),
          ),
          child: const Icon(
            Icons.delete_outline_rounded,
            color: Colors.white,
            size: 24,
          ),
        ),
        child: AnimatedBuilder(
          animation: Listenable.merge([_slideController, _fadeController]),
          builder: (context, child) {
            final slideValue = CurvedAnimation(
              parent: _slideController,
              curve: Interval(
                delay,
                (delay + 0.55).clamp(0.0, 1.0),
                curve: Curves.easeOutCubic,
              ),
            ).value;

            final fadeValue = CurvedAnimation(
              parent: _fadeController,
              curve: Interval(
                delay,
                (delay + 0.6).clamp(0.0, 1.0),
                curve: Curves.easeOut,
              ),
            ).value;

            return Transform.translate(
              offset: Offset(0, 18 * (1 - slideValue)),
              child: Opacity(opacity: fadeValue, child: child),
            );
          },
          child: CFCard(
            onTap: () => _handleNotificationTap(notification),
            padding: const EdgeInsets.all(16),
            borderColor: isUnread
                ? (c.isDark ? CF.volt.withValues(alpha: 0.65) : CF.voltDeep)
                : c.border,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Icon well with subtle pulse when unread
                AnimatedBuilder(
                  animation: isUnread
                      ? _pulseController
                      : const AlwaysStoppedAnimation<double>(0),
                  builder: (context, child) {
                    if (!isUnread) {
                      return child!;
                    }
                    final scale = 1.0 + (_pulseController.value * 0.04);
                    return Transform.scale(scale: scale, child: child);
                  },
                  child: CFIconBadge(
                    icon: notification.icon,
                    color: notification.iconColor,
                    size: 46,
                  ),
                ),

                const SizedBox(width: 14),

                // Content
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              notification.title,
                              style: CFType.title(
                                15,
                                color: c.text,
                                weight:
                                    isUnread ? FontWeight.w700 : FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isUnread) ...[
                            const SizedBox(width: 8),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: CF.volt,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        notification.body,
                        style: CFType.body(
                          13,
                          color: c.textMuted,
                          weight: FontWeight.w400,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: c.textFaint,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            notification.timeAgo.toUpperCase(),
                            style: CFType.label(
                              color: c.textFaint,
                              size: 10,
                              weight: FontWeight.w700,
                            ),
                          ),
                          if (notification.payload != null &&
                              notification.payload!.isNotEmpty) ...[
                            const Spacer(),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 14,
                              color: c.accentText,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
