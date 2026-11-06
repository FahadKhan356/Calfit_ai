/// Sentinel used for "no daily cap". Large enough to never be reached, small
/// enough to stay a plain `int` in Postgres and JSON.
const int kUnlimitedQuota = 1000000;

/// Single source of truth for what each plan can do. The Supabase function
/// `resolve_plan_limits` (migration 013) mirrors these numbers server-side —
/// change both together.
///
/// | Feature                  | Free     | Pro (any paid plan) |
/// |--------------------------|----------|---------------------|
/// | AI food photo scans      | 3 / day  | Unlimited           |
/// | AI coach chats           | 3 / day  | 100 / day           |
/// | AI posture coach workout | 3 / day  | Unlimited           |
/// | Calories + macros        | yes      | yes                 |
/// | Micronutrients           | locked   | yes                 |
class PlanLimits {
  const PlanLimits({
    required this.dailyChats,
    required this.dailyScans,
    this.dailyPostureWorkouts = 3,
  });

  final int dailyChats;
  final int dailyScans;
  final int dailyPostureWorkouts;

  bool get hasUnlimitedScans => dailyScans >= kUnlimitedQuota;
  bool get hasUnlimitedPosture => dailyPostureWorkouts >= kUnlimitedQuota;

  static const PlanLimits free = PlanLimits(
    dailyChats: 3,
    dailyScans: 3,
    dailyPostureWorkouts: 3,
  );
  static const PlanLimits pro = PlanLimits(
    dailyChats: 100,
    dailyScans: kUnlimitedQuota,
    dailyPostureWorkouts: kUnlimitedQuota,
  );

  /// Every plan id the app / database / stores may use for a paid tier.
  static const Set<String> paidPlans = {
    'monthly',
    'premium_monthly',
    'annual',
    'yearly',
    'premium_yearly',
    'lifetime',
    'premium_lifetime',
  };

  static bool isPaid(String planType) =>
      paidPlans.contains(planType.trim().toLowerCase());

  static PlanLimits forPlan(String planType) => isPaid(planType) ? pro : free;
}
