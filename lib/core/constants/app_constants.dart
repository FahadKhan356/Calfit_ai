import 'package:flutter_dotenv/flutter_dotenv.dart';

class AppConstants {
  // App Info
  static const String appName = 'Calfit AI';
  static const String appVersion = '1.0.0';

  /// Reads a `.env` value without throwing.
  ///
  /// `flutter_dotenv` throws `NotInitializedError` if `dotenv.load()` has not
  /// run yet (unit tests, background isolates), so every getter below falls
  /// back to its documented default instead of crashing the caller.
  static String envValue(String key, String fallback) {
    try {
      final value = dotenv.env[key];
      return (value == null || value.isEmpty) ? fallback : value;
    } catch (_) {
      return fallback;
    }
  }

  // Supabase Configuration (from .env file)
  static String get supabaseUrl =>
      envValue('SUPABASE_URL', 'YOUR_SUPABASE_URL_HERE');
  static String get supabaseAnonKey =>
      envValue('SUPABASE_ANON_KEY', 'YOUR_SUPABASE_ANON_KEY_HERE');

  // RevenueCat. Leave this empty during local development to use the mock
  // subscription flow; set it when the store products are ready.
  static String get revenueCatApiKey => envValue('REVENUECAT_API_KEY', '');
  static bool get subscriptionDevelopmentMode =>
      envValue('SUBSCRIPTION_DEVELOPMENT_MODE', 'false').toLowerCase() ==
      'true';

  // Nutrition APIs (from .env file)
  // OpenFoodFacts — free, no key required
  static const String openFoodFactsSearchBase =
      'https://us.openfoodfacts.org/api/v2/search';
  static const String openFoodFactsFallbackSearchBase =
      'https://world.openfoodfacts.org/api/v2/search';
  static const String openFoodFactsProductBase =
      'https://us.openfoodfacts.org/api/v0/product';
  // CalorieNinjas — free natural-language API, key from https://calorieninjas.com/api
  static String get calorieNinjasApiKey =>
      envValue('CALORIE_NINJAS_API_KEY', '');
  static String get calorieNinjasApiBase => envValue(
      'CALORIE_NINJAS_API_BASE', 'https://api.calorieninjas.com/v1/nutrition');

  // Google Gemini — powers the AI Health Coach. Free key from
  // https://aistudio.google.com/app/apikey. When the key is empty the coach
  // falls back to locally-generated, context-aware answers.
  static String get geminiApiKey => envValue('GEMINI_API_KEY', '');
  // gemini-1.5-flash has been retired by the API (404), so 2.5 Flash is the
  // working default; override with GEMINI_MODEL in .env if needed.
  static String get geminiModel => envValue('GEMINI_MODEL', 'gemini-2.5-flash');
  static String get geminiApiBase => envValue(
      'GEMINI_API_BASE', 'https://generativelanguage.googleapis.com/v1beta');
  static String get fatSecretClientId => envValue('FATSECRET_CLIENT_ID', '');
  static String get fatSecretClientSecret =>
      envValue('FATSECRET_CLIENT_SECRET', '');
  static String get usdaApiKey =>
      envValue('USDA_API_KEY', 'bjw4xgN7S5EqQHqycCbyyf1Co2vNhbg549Y1fqeb');
  static String get usdaApiBase =>
      envValue('USDA_API_BASE', 'https://api.nal.usda.gov/fdc/v1');

  // AI Coach context layer
  static const int aiContextHistoryDays = 7;
  static const int aiContextWeightDays = 30;
  static const int aiContextMaxRecentMeals = 40;
  static const int aiCoachMaxOutputTokens = 2048;
  static const Duration aiContextCacheTtl = Duration(minutes: 3);
  static const int aiCoachTimeoutSeconds = 30;

  // Timeouts
  static const int apiTimeoutSeconds = 30;
  static const int connectionTimeoutSeconds = 15;

  // Database
  static const String usersTable = 'users';
  static const String mealsTable = 'meals';
  static const String weightTrackingTable = 'weight_tracking';
  static const String waterIntakeTable = 'water_intake';
  static const String achievementsTable = 'achievements';
  static const String gamificationTable = 'gamification';

  // Pagination
  static const int pageSize = 20;

  // Validation
  static const int minPasswordLength = 8;
  static const int minNameLength = 2;
  static const int maxNameLength = 50;

  // UI Constants
  static const double defaultPadding = 16;
  static const double defaultRadius = 12;
  static const double largeRadius = 20;
  static const double smallRadius = 8;

  // Animation Durations
  static const int shortAnimationDuration = 300;
  static const int mediumAnimationDuration = 500;
  static const int longAnimationDuration = 800;

  // Storage Keys
  static const String userTokenKey = 'user_token';
  static const String userDataKey = 'user_data';
  static const String onboardingCompletedKey = 'onboarding_completed';
  static const String themeKey = 'theme';
  static const String languageKey = 'language';
}
