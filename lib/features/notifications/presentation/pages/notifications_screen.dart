import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/local_notification_service.dart';
import '../../../../shared/theme/app_theme.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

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

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _bg => _isDark ? AppDarkColors.background : const Color(AppColors.background);
  Color get _surface => _isDark ? AppDarkColors.surface : const Color(AppColors.surface);
  Color get _surfaceLight => _isDark ? AppDarkColors.surfaceAlt : const Color(AppColors.surfaceLight);
  Color get _textPrimary => _isDark ? AppDarkColors.textPrimary : const Color(AppColors.textPrimary);
  Color get _textSecondary => _isDark ? AppDarkColors.textSecondary : const Color(AppColors.textSecondary);
  Color get _textTertiary => _isDark ? AppDarkColors.textTertiary : const Color(AppColors.textTertiary);
  Color get _border => _isDark ? AppDarkColors.border : const Color(0xFFE2E8F0);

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
      duration: const Duration(milliseconds: 600),
    );

    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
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
      _fadeController.forward(from: 0);
      _slideController.forward(from: 0);
    }
  }

  Future<void> _markAllAsRead() async {
    HapticFeedback.lightImpact();
    await LocalNotificationService.instance.markAllAsRead();
    if (mounted) {
      setState(() {
        for (final item in _allNotifications) {
          item.isRead = true;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All notifications marked as read'),
          duration: Duration(seconds: 2),
          backgroundColor: Color(AppColors.authPurple),
        ),
      );
    }
  }

  Future<void> _sendTestNotification() async {
    HapticFeedback.mediumImpact();
    await LocalNotificationService.instance.showNotification(
      title: 'FitFuel AI Hydration Reminder 💧',
      body: 'Time to drink 250ml water! Stay hydrated to keep your fitness streak on track.',
      type: NotificationType.hydration,
      payload: '/water-tracker',
    );
    await _loadNotifications();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Real local notification sent! Check your notification banner.'),
          duration: Duration(seconds: 2),
          backgroundColor: Color(AppColors.authPurple),
        ),
      );
    }
  }

  Future<void> _handleNotificationTap(NotificationHistoryItem item) async {
    HapticFeedback.selectionClick();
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
        context.push(item.payload!);
      } catch (_) {}
    }
  }

  Future<void> _deleteNotification(NotificationHistoryItem item) async {
    HapticFeedback.mediumImpact();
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
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _bg,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──
              _buildHeader(),

              const SizedBox(height: 16),

              // ── Filter and Action Chips ──
              _buildFilterChips(),

              const SizedBox(height: 12),

              // ── Notification List or Empty State ──
              Expanded(
                child: _loading
                    ? Center(
                        child: CircularProgressIndicator(
                          color: const Color(AppColors.authPurple),
                        ),
                      )
                    : _displayedNotifications.isEmpty
                        ? _buildEmptyState()
                        : RefreshIndicator(
                            color: const Color(AppColors.authPurple),
                            onRefresh: _loadNotifications,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                              itemCount: _displayedNotifications.length,
                              itemBuilder: (context, index) =>
                                  _buildNotificationCard(index),
                            ),
                          ),
              ),
            ],
          ),
        ),
      );

  Widget _buildHeader() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Row(
          children: [
            // Back button
            GestureDetector(
              onTap: () => context.canPop() ? context.pop() : null,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _border,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: _isDark ? 0.2 : 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 18,
                  color: _textPrimary,
                ),
              ),
            ),

            const SizedBox(width: 14),

            // Title with real unread count
            Expanded(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Notifications',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _textPrimary,
                        letterSpacing: -0.3,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  if (_unreadCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(AppColors.authPurple),
                            Color(AppColors.authPurpleDark),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(AppColors.authPurple).withValues(alpha: 0.3),
                            blurRadius: 10,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Text(
                        '$_unreadCount new',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(width: 8),

            // Mark all as read button
            if (_unreadCount > 0)
              GestureDetector(
                onTap: _markAllAsRead,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _isDark ? AppDarkColors.surfaceAlt : const Color(AppColors.authPurpleBg),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isDark ? _border : const Color(AppColors.authPurple).withValues(alpha: 0.2),
                      width: 1.2,
                    ),
                  ),
                  child: Text(
                    'Mark all read',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _isDark ? const Color(0xFF818CF8) : const Color(AppColors.authPurple),
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _buildFilterChips() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            // All Chip
            _filterChip(label: 'All (${_allNotifications.length})', filter: 'all'),
            const SizedBox(width: 8),

            // Unread Chip
            _filterChip(label: 'Unread ($_unreadCount)', filter: 'unread'),
            const Spacer(),

            // Test Notification Trigger Button
            GestureDetector(
              onTap: _sendTestNotification,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.3),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.send_rounded, size: 13, color: Color(0xFF6366F1)),
                    SizedBox(width: 4),
                    Text(
                      'Test Alert',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF6366F1),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _filterChip({required String label, required String filter}) {
    final isSelected = _selectedFilter == filter;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedFilter = filter);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(AppColors.authPurple)
              : (_isDark ? AppDarkColors.surfaceAlt : Colors.white),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected
                ? const Color(AppColors.authPurple)
                : _border,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(AppColors.authPurple).withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? Colors.white : _textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: const Color(AppColors.authPurple).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.notifications_none_rounded,
                  size: 40,
                  color: Color(AppColors.authPurple),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _selectedFilter == 'unread'
                    ? 'No unread notifications'
                    : 'No notifications yet',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _selectedFilter == 'unread'
                    ? 'You have caught up with all your daily health alerts!'
                    : 'Your workout achievements, hydration alerts, and daily meal reminders will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: _textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _sendTestNotification,
                icon: const Icon(Icons.notifications_active_rounded, size: 16),
                label: const Text('Send Test Notification'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(AppColors.authPurple),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _buildNotificationCard(int index) {
    final notification = _displayedNotifications[index];
    final delay = (index * 0.05).clamp(0.0, 0.4);

    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _deleteNotification(notification),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
      ),
      child: AnimatedBuilder(
        animation: Listenable.merge([_slideController, _fadeController]),
        builder: (context, child) {
          final slideAnimation = CurvedAnimation(
            parent: _slideController,
            curve: Interval(delay, (delay + 0.5).clamp(0.0, 1.0), curve: Curves.easeOutCubic),
          ).value;

          final fadeAnimation = CurvedAnimation(
            parent: _fadeController,
            curve: Interval(delay, (delay + 0.6).clamp(0.0, 1.0), curve: Curves.easeIn),
          ).value;

          return Transform.translate(
            offset: Offset(0, 30 * (1 - slideAnimation)),
            child: Opacity(
              opacity: fadeAnimation,
              child: child,
            ),
          );
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                _surface,
                _surfaceLight,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: _isDark ? 0.2 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => _handleNotificationTap(notification),
              borderRadius: BorderRadius.circular(20),
              splashColor: const Color(AppColors.authPurple).withValues(alpha: 0.08),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: !notification.isRead
                        ? const Color(AppColors.authPurple).withValues(alpha: _isDark ? 0.6 : 0.3)
                        : (_isDark ? _border : Colors.transparent),
                    width: !notification.isRead ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Icon with pulse animation if unread
                    AnimatedBuilder(
                      animation: !notification.isRead
                          ? _pulseController
                          : const AlwaysStoppedAnimation(1),
                      builder: (context, child) {
                        if (notification.isRead) return child!;
                        final scale = 1.0 + (_pulseController.value * 0.04);
                        return Transform.scale(
                          scale: scale,
                          child: child,
                        );
                      },
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: _isDark
                              ? notification.iconColor.withValues(alpha: 0.16)
                              : notification.iconBg,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Icon(
                          notification.icon,
                          color: notification.iconColor,
                          size: 24,
                        ),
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
                              Flexible(
                                child: Text(
                                  notification.title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: !notification.isRead
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: _textPrimary,
                                    letterSpacing: -0.2,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ),
                              if (!notification.isRead) ...[
                                const SizedBox(width: 6),
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    color: Color(AppColors.authPurple),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),

                          const SizedBox(height: 5),

                          Text(
                            notification.body,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w400,
                              color: _textSecondary,
                              height: 1.4,
                            ),
                          ),

                          const SizedBox(height: 8),

                          Row(
                            children: [
                              Icon(
                                Icons.access_time_rounded,
                                size: 13,
                                color: _textTertiary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                notification.timeAgo,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                  color: _textTertiary,
                                ),
                              ),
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
        ),
      ),
    );
  }
}