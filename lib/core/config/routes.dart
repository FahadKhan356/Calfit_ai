import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/achievements/presentation/pages/achievements_screen.dart';
import '../../features/ai_coach/presentation/pages/ai_coach_screen.dart';
import '../../features/analytics/presentation/pages/analytics_screen.dart';
import '../../features/auth/presentation/pages/login_screen.dart';
import '../../features/auth/presentation/pages/signup_screen.dart';
import '../../features/auth/presentation/pages/splash_screen.dart';
import '../../features/barcode/presentation/pages/barcode_scanner_screen.dart';
import '../../features/calendar/presentation/pages/activity_calendar_screen.dart';
import '../../screens/food_search_screen.dart';
import '../../features/home/presentation/pages/home_screen.dart';
import '../../features/home/presentation/pages/welcome_screen.dart';
import '../../features/meal_tracking/presentation/pages/meal_tracking_screen.dart';
import '../../features/notifications/presentation/pages/notifications_screen.dart';
import '../../features/onboarding/presentation/pages/goal_selection_screen.dart';
import '../../features/onboarding/presentation/pages/onboarding_flow_screen.dart';
import '../../features/onboarding/presentation/pages/personalization_screen.dart';
import '../../features/profile/presentation/pages/health_goals_screen.dart';
import '../../features/profile/presentation/pages/personal_info_screen.dart';
import '../../features/profile/presentation/pages/profile_screen.dart';
import '../../features/subscription/presentation/pages/subscription_screen.dart';
import '../../features/water_tracker/presentation/pages/water_tracker_screen.dart';
import '../../features/weight_tracker/presentation/pages/bmi_screen.dart';
import '../../features/weight_tracker/presentation/pages/weight_tracker_screen.dart';
import '../../features/posture_coach/screens/posture_coach_screen.dart';
import '../../screens/camera_scan_screen.dart';

class AppRoutes {
  static const String splash = '/';
  static const String postureCoach = '/posture-coach';
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String onboarding = '/onboarding';
  static const String goalSelection = '/goal-selection';
  static const String personalization = '/personalization';
  static const String home = '/home';
  static const String foodScanner = '/food-scanner';
  static const String foodSearch = '/food-search';
  static const String mealTracking = '/meal-tracking';
  static const String waterTracker = '/water-tracker';
  static const String weightTracker = '/weight-tracker';
  static const String analytics = '/analytics';
  static const String aiCoach = '/ai-coach';
  static const String achievements = '/achievements';
  static const String profile = '/profile';
  static const String personalInfo = '/personal-info';
  static const String healthGoals = '/health-goals';
  static const String subscription = '/subscription';
  static const String bmi = '/bmi';
  static const String notifications = '/notifications';
  static const String barcode = '/barcode';
  static const String activityCalendar = '/activity-calendar';
}

final goRouter = GoRouter(
  initialLocation: AppRoutes.splash,
  routes: [
    GoRoute(
      path: AppRoutes.splash,
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: AppRoutes.welcome,
      builder: (context, state) => const WelcomeScreen(),
    ),
    GoRoute(
      path: AppRoutes.onboarding,
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const OnboardingFlowScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final fade = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          final scale = Tween<double>(begin: 0.96, end: 1).animate(
            CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ),
          );
          return FadeTransition(
            opacity: fade,
            child: ScaleTransition(
              scale: scale,
              child: child,
            ),
          );
        },
      ),
    ),
    GoRoute(
      path: AppRoutes.goalSelection,
      builder: (context, state) => const GoalSelectionScreen(),
    ),
    GoRoute(
      path: AppRoutes.personalization,
      builder: (context, state) => const PersonalizeScreen(),
    ),
    GoRoute(
      path: AppRoutes.login,
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: AppRoutes.signup,
      builder: (context, state) => const SignupScreen(),
    ),
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: AppRoutes.foodScanner,
      builder: (context, state) => const CameraScanScreen(),
    ),
    GoRoute(
      path: AppRoutes.foodSearch,
      builder: (context, state) => FoodSearchScreen(
        onFoodSelected: state.uri.queryParameters['onFoodSelected'] == 'true'
            ? (foodName, calories, protein, carbs, fat) {
                // Handle food selection from meal tracking
              }
            : null,
      ),
    ),
    GoRoute(
      path: AppRoutes.mealTracking,
      builder: (context, state) => const MealTrackingScreen(),
    ),
    GoRoute(
      path: AppRoutes.waterTracker,
      builder: (context, state) => const WaterTrackerScreen(),
    ),
    GoRoute(
      path: '/water',
      redirect: (context, state) => AppRoutes.waterTracker,
    ),
    GoRoute(
      path: AppRoutes.weightTracker,
      builder: (context, state) => const WeightTrackerScreen(),
    ),
    GoRoute(
      path: AppRoutes.bmi,
      builder: (context, state) => const BmiScreen(),
    ),
    GoRoute(
      path: AppRoutes.analytics,
      builder: (context, state) => const AnalyticsScreen(),
    ),
    GoRoute(
      path: AppRoutes.aiCoach,
      builder: (context, state) => const AiCoachScreen(),
    ),
    GoRoute(
      path: AppRoutes.achievements,
      builder: (context, state) => const AchievementsScreen(),
    ),
    GoRoute(
      path: AppRoutes.profile,
      builder: (context, state) => const ProfileScreen(),
    ),
    GoRoute(
      path: AppRoutes.personalInfo,
      builder: (context, state) => const PersonalInfoScreen(),
    ),
    GoRoute(
      path: AppRoutes.healthGoals,
      builder: (context, state) => const HealthGoalsScreen(),
    ),
    GoRoute(
      path: AppRoutes.subscription,
      builder: (context, state) => const SubscriptionScreen(),
    ),
    GoRoute(
      path: AppRoutes.notifications,
      builder: (context, state) => const NotificationsScreen(),
    ),
    GoRoute(
      path: AppRoutes.barcode,
      builder: (context, state) => const BarcodeScannerScreen(),
    ),
    GoRoute(
      path: AppRoutes.activityCalendar,
      builder: (context, state) => const ActivityCalendarScreen(),
    ),
    GoRoute(
      path: AppRoutes.postureCoach,
      builder: (context, state) => const PostureCoachScreen(),
    ),
  ],
);
