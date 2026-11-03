import 'package:fitfuel_ai/features/achievements/presentation/bloc/achievements_bloc.dart';
import 'package:fitfuel_ai/features/ai_coach/data/services/ai_context_service.dart';
import 'package:fitfuel_ai/features/ai_coach/data/services/gemini_service.dart';
import 'package:fitfuel_ai/features/ai_coach/presentation/bloc/ai_coach_bloc.dart';
import 'package:fitfuel_ai/features/analytics/presentation/bloc/analytics_bloc.dart';
import 'package:fitfuel_ai/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitfuel_ai/features/barcode/presentation/bloc/barcode_bloc.dart';
import 'package:fitfuel_ai/features/food_scanner/presentation/bloc/food_scan_bloc.dart';
import 'package:fitfuel_ai/features/food_search/presentation/bloc/food_search_bloc.dart';
import 'package:fitfuel_ai/features/meal_tracking/presentation/bloc/meal_tracking_bloc.dart';
import 'package:fitfuel_ai/features/notifications/presentation/bloc/notifications_bloc.dart';
import 'package:fitfuel_ai/features/onboarding/domain/repositories/onboarding_repository.dart';
import 'package:fitfuel_ai/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:fitfuel_ai/features/profile/domain/repositories/profile_repository.dart';
import 'package:fitfuel_ai/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:fitfuel_ai/features/subscription/presentation/bloc/subscription_bloc.dart';
import 'package:fitfuel_ai/features/water_tracker/presentation/bloc/water_tracker_bloc.dart';
import 'package:fitfuel_ai/features/weight_tracker/presentation/bloc/weight_tracker_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/food_search/data/datasources/nutrition_api_datasource.dart';
import '../../features/notifications/data/repositories/notification_repository_impl.dart';
import '../../features/notifications/domain/repositories/notification_repository.dart';
import '../../features/onboarding/data/repositories/onboarding_repository_impl.dart';
import '../../features/profile/data/repositories/profile_repository_impl.dart';
import '../data/datasources/supabase_remote_datasource.dart';
import '../data/repositories/ai_coach_repository_impl.dart';
import '../data/repositories/analytics_repository_impl.dart';
import '../data/repositories/auth_repository_impl.dart';
import '../data/repositories/barcode_repository_impl.dart';
import '../data/repositories/food_scan_repository_impl.dart';
import '../data/repositories/food_search_repository_impl.dart';
import '../data/repositories/gamification_repository_impl.dart';
import '../data/repositories/meal_repository_impl.dart';
import '../data/repositories/subscription_repository_impl.dart';
import '../data/repositories/user_repository_impl.dart';
import '../data/repositories/water_repository_impl.dart';
import '../data/repositories/weight_repository_impl.dart';
import '../domain/repositories/ai_coach_repository.dart';
import '../domain/repositories/analytics_repository.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/barcode_repository.dart';
import '../domain/repositories/food_scan_repository.dart';
import '../domain/repositories/food_search_repository.dart';
import '../domain/repositories/gamification_repository.dart';
import '../domain/repositories/meal_repository.dart';
import '../domain/repositories/subscription_repository.dart';
import '../domain/repositories/user_repository.dart';
import '../domain/repositories/water_repository.dart';
import '../domain/repositories/weight_repository.dart';
import '../domain/repositories/ai_quota_repository.dart';
import '../data/repositories/ai_quota_repository_impl.dart';
import '../../features/ai_coach/data/services/gemini_flash_service.dart';
import '../domain/usecases/all_usecases.dart';
import '../services/entitlement_service.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  // Supabase Client
  final supabase = Supabase.instance.client;
  sl.registerLazySingleton<SupabaseClient>(() => supabase);

  // Data Sources
  sl.registerLazySingleton<SupabaseRemoteDataSource>(
    () => SupabaseRemoteDataSource(sl()),
  );
  sl.registerLazySingleton<NutritionApiDataSource>(
    NutritionApiDataSource.new,
  );

  // AI Coach services: the read-only context layer (Supabase history) and the
  // Gemini client that turns that context into a grounded answer.
  sl.registerLazySingleton<AiContextService>(
    () => AiContextService(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<GeminiService>(GeminiService.new);
  sl.registerLazySingleton<GeminiFlashService>(GeminiFlashService.new);
  sl.registerLazySingleton<AiQuotaRepository>(
    () => AiQuotaRepositoryImpl(client: sl<SupabaseClient>()),
  );

  // Repositories
  sl.registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(sl()));
  sl.registerLazySingleton<UserRepository>(() => UserRepositoryImpl(sl()));
  sl.registerLazySingleton<ProfileRepository>(
      () => ProfileRepositoryImpl(sl()));
  sl.registerLazySingleton<OnboardingRepository>(
      () => OnboardingRepositoryImpl(sl()));
  sl.registerLazySingleton<MealRepository>(() => MealRepositoryImpl(sl()));
  sl.registerLazySingleton<FoodSearchRepository>(() => FoodSearchRepositoryImpl(
      sl<SupabaseRemoteDataSource>(), sl<NutritionApiDataSource>()));
  sl.registerLazySingleton<FoodScanRepository>(
      () => FoodScanRepositoryImpl(sl()));
  sl.registerLazySingleton<BarcodeRepository>(() => BarcodeRepositoryImpl(
      sl<SupabaseRemoteDataSource>(), sl<NutritionApiDataSource>()));
  sl.registerLazySingleton<WaterRepository>(() => WaterRepositoryImpl(sl()));
  sl.registerLazySingleton<WeightRepository>(() => WeightRepositoryImpl(sl()));
  sl.registerLazySingleton<AnalyticsRepository>(
      () => AnalyticsRepositoryImpl(sl()));
  sl.registerLazySingleton<AiCoachRepository>(() => AiCoachRepositoryImpl(
        sl<SupabaseClient>(),
        sl<AiContextService>(),
        sl<GeminiService>(),
      ));
  sl.registerLazySingleton<SubscriptionRepository>(
      () => SubscriptionRepositoryImpl(sl()));
  sl.registerLazySingleton<EntitlementService>(
    () => EntitlementService(
      subscriptions: sl<SubscriptionRepository>(),
      quota: sl<AiQuotaRepository>(),
    ),
  );
  sl.registerLazySingleton<NotificationRepository>(
      () => NotificationRepositoryImpl(sl<SupabaseRemoteDataSource>()));
  // Gamification: the XP/badge/level rules live in the pure XpEngine, so this
  // repository only reads counters and persists what the engine decided.
  sl.registerLazySingleton<GamificationRepository>(
      () => GamificationRepositoryImpl(sl<SupabaseRemoteDataSource>()));

  // Use Cases
  sl.registerLazySingleton<SignInWithEmailUseCase>(
      () => SignInWithEmailUseCase(sl()));
  sl.registerLazySingleton<SignUpWithEmailUseCase>(
      () => SignUpWithEmailUseCase(sl()));
  sl.registerLazySingleton<LoadUserProfileUseCase>(
      () => LoadUserProfileUseCase(sl()));
  sl.registerLazySingleton<UpdateUserProfileUseCase>(
      () => UpdateUserProfileUseCase(sl()));
  sl.registerLazySingleton<FetchHomeDashboardUseCase>(
      () => FetchHomeDashboardUseCase(sl(), sl(), sl()));
  sl.registerLazySingleton<SearchFoodUseCase>(() => SearchFoodUseCase(sl()));
  sl.registerLazySingleton<ScanFoodImageUseCase>(
      () => ScanFoodImageUseCase(sl()));
  sl.registerLazySingleton<SaveScanResultUseCase>(
      () => SaveScanResultUseCase(sl()));
  sl.registerLazySingleton<SearchBarcodeUseCase>(
      () => SearchBarcodeUseCase(sl()));
  sl.registerLazySingleton<AddMealUseCase>(() => AddMealUseCase(sl()));
  sl.registerLazySingleton<UpdateMealUseCase>(() => UpdateMealUseCase(sl()));
  sl.registerLazySingleton<DeleteMealUseCase>(() => DeleteMealUseCase(sl()));
  sl.registerLazySingleton<TrackWaterUseCase>(() => TrackWaterUseCase(sl()));
  sl.registerLazySingleton<TrackWeightUseCase>(() => TrackWeightUseCase(sl()));
  sl.registerLazySingleton<FetchAnalyticsUseCase>(
      () => FetchAnalyticsUseCase(sl()));
  sl.registerLazySingleton<FetchCalendarTrackingUseCase>(
      () => FetchCalendarTrackingUseCase(sl(), sl()));
  sl.registerLazySingleton<SendAiCoachMessageUseCase>(
      () => SendAiCoachMessageUseCase(sl()));
  sl.registerLazySingleton<GenerateAiCoachReplyUseCase>(
      () => GenerateAiCoachReplyUseCase(sl()));
  sl.registerLazySingleton<SubscribePremiumUseCase>(
      () => SubscribePremiumUseCase(sl()));

  // BLoCs (lazy as they'll be created when needed)
  sl.registerFactory<AuthBloc>(() => AuthBloc(
        signIn: sl(),
        signUp: sl(),
        authRepository: sl(),
      ));
  sl.registerFactory<ProfileBloc>(() => ProfileBloc(
        profileRepository: sl(),
      ));
  sl.registerFactory<OnboardingBloc>(() => OnboardingBloc(
        onboardingRepository: sl(),
        dataSource: sl(),
      ));
  sl.registerFactory<MealTrackingBloc>(() => MealTrackingBloc(
        mealRepository: sl(),
      ));
  sl.registerFactory<WaterTrackerBloc>(() => WaterTrackerBloc(
        waterRepository: sl(),
      ));
  sl.registerFactory<WeightTrackerBloc>(() => WeightTrackerBloc(
        weightRepository: sl(),
      ));
  sl.registerFactory<BarcodeBloc>(() => BarcodeBloc(
        barcodeRepository: sl(),
      ));
  sl.registerFactory<FoodScanBloc>(() => FoodScanBloc(
        foodScanRepository: sl(),
      ));
  sl.registerFactory<NotificationsBloc>(() => NotificationsBloc(
        notificationRepository: sl<NotificationRepository>(),
      ));
  sl.registerFactory<SubscriptionBloc>(() => SubscriptionBloc(
        subscriptionRepository: sl(),
        aiQuotaRepository: sl(),
        entitlementService: sl(),
      ));
  sl.registerFactory<AnalyticsBloc>(() => AnalyticsBloc(
        fetchCalendarTrackingUseCase: sl(),
      ));
  sl.registerFactory<AchievementsBloc>(() => AchievementsBloc(
        gamificationRepository: sl<GamificationRepository>(),
      ));
  sl.registerFactory<AiCoachBloc>(() => AiCoachBloc(
        aiCoachRepository: sl(),
        aiQuotaRepository: sl(),
      ));
  sl.registerFactory<FoodSearchBloc>(() => FoodSearchBloc(
        searchFoodUseCase: sl(),
      ));
}

// Helper to get all providers for MaterialApp
List<BlocProvider> get blocProviders => [
      BlocProvider<AuthBloc>(create: (_) => sl<AuthBloc>()),
      BlocProvider<SubscriptionBloc>(create: (_) => sl<SubscriptionBloc>()),
    ];
