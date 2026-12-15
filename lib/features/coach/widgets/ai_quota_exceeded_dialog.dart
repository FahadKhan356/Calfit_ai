import 'package:fitfuel_ai/core/config/routes.dart';
import 'package:fitfuel_ai/core/domain/entities/plan_limits.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';

/// Flat athletic Paywall / Quota Exceeded Bottom Sheet shown when
/// free or tier daily AI quotas (Chat, Food Scan, or Posture Coach) are exhausted.
class AiQuotaExceededDialog extends StatelessWidget {
  const AiQuotaExceededDialog({
    super.key,
    required this.quotaType, // 'chat', 'scan', or 'posture'
    required this.usedToday,
    required this.dailyLimit,
    required this.planType,
  });

  final String quotaType;
  final int usedToday;
  final int dailyLimit;
  final String planType;

  static Future<void> show(
    BuildContext context, {
    required String quotaType,
    required int usedToday,
    required int dailyLimit,
    required String planType,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => AiQuotaExceededDialog(
        quotaType: quotaType,
        usedToday: usedToday,
        dailyLimit: dailyLimit,
        planType: planType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final isChat = quotaType == 'chat';
    final isPosture = quotaType == 'posture';
    final typeName = isChat
        ? 'AI Coach Chat'
        : isPosture
            ? 'AI Posture Coach'
            : 'Food Scan';

    final subtitle = isChat
        ? "You've used $usedToday of $dailyLimit free queries today. Upgrade to Pro for up to ${PlanLimits.pro.dailyChats} coach chats a day."
        : isPosture
            ? "You've used $usedToday of $dailyLimit free AI posture sessions today. Upgrade to Pro for unlimited AI exercise tracking, rep counting & form corrections."
            : "You've used $usedToday of $dailyLimit free AI scans today. Upgrade to Pro for unlimited AI scans and full micronutrient insights.";

    return Container(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 32),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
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
          const SizedBox(height: 6),

          // Limit tag + icon badge
          const CFTag('LIMIT'),
          const SizedBox(height: 14),
          const CFIconBadge(
            icon: Icons.bolt_rounded,
            color: CF.volt,
            size: 56,
            solid: true,
          ),
          const SizedBox(height: 16),

          // Headline
          Text(
            'DAILY ${typeName.toUpperCase()} LIMIT',
            textAlign: TextAlign.center,
            style: CFType.display(26, color: c.text),
          ),
          const SizedBox(height: 8),

          // Subtitle
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: CFType.body(13.5, color: c.textMuted, height: 1.45),
          ),
          const SizedBox(height: 20),

          // Plan Comparison Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: c.surfaceAlt,
              borderRadius: BorderRadius.circular(CF.rTile),
              border: Border.all(color: c.border),
            ),
            child: Column(
              children: [
                _buildTierRow(
                  context,
                  tier: 'Free',
                  details:
                      '${PlanLimits.free.dailyChats} chats · ${PlanLimits.free.dailyScans} scans · ${PlanLimits.free.dailyPostureWorkouts} workouts / day',
                  isCurrent: !PlanLimits.isPaid(planType),
                ),
                Divider(height: 18, color: c.borderSubtle),
                _buildTierRow(
                  context,
                  tier: r'Pro (from $4.99/mo)',
                  details:
                      '${PlanLimits.pro.dailyChats} chats · Unlimited scans & workouts',
                  isHighlighted: true,
                ),
                Divider(height: 18, color: c.borderSubtle),
                _buildTierRow(
                  context,
                  tier: 'Pro includes',
                  details: 'Live rep tracking, form checks, macros & more',
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Upgrade CTA
          CFButton(
            label: 'Upgrade to Pro',
            icon: Icons.bolt_rounded,
            onPressed: () {
              Navigator.of(context).pop();
              context.push(AppRoutes.subscription);
            },
          ),
          const SizedBox(height: 8),

          // Dismiss Button
          CFButton(
            label: 'Maybe Later',
            variant: CFButtonVariant.ghost,
            height: 44,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _buildTierRow(
    BuildContext context, {
    required String tier,
    required String details,
    bool isCurrent = false,
    bool isHighlighted = false,
  }) {
    final c = context.cf;
    return Row(
      children: [
        if (isCurrent)
          Container(
            margin: const EdgeInsets.only(right: 10),
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.textFaint, width: 1.5),
            ),
          )
        else if (isHighlighted)
          Container(
            margin: const EdgeInsets.only(right: 10),
            width: 18,
            height: 18,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: CF.volt,
            ),
            child: const Icon(Icons.check_rounded, size: 12, color: CF.onVolt),
          )
        else
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Icon(Icons.star_rounded, size: 18, color: c.accentText),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tier,
                style: CFType.title(
                  13.5,
                  color: isHighlighted ? c.accentText : c.text,
                  weight: isHighlighted ? FontWeight.w800 : FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                details,
                style: CFType.body(
                  12,
                  color: c.textMuted,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
