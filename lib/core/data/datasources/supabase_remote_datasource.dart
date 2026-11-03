import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/barcode_model.dart';
import '../models/food_item_model.dart';
import '../models/meal_model.dart';
import '../models/scan_result_model.dart';
import '../models/subscription_model.dart';
import '../models/user_model.dart';
import '../models/water_model.dart';
import '../models/weight_model.dart';

class SupabaseRemoteDataSource {

  SupabaseRemoteDataSource(this._client);
  final SupabaseClient _client;

  // ==================== AUTH ====================
  Future<UserModel> signInWithEmail(String email, String password) async {
    final response = await _client.auth.signInWithPassword(email: email, password: password);
    final user = response.user!;
    return UserModel(id: user.id, email: user.email);
  }

  Future<UserModel> signUpWithEmail(String email, String password) async {
    final response = await _client.auth.signUp(email: email, password: password);
    final user = response.user!;
    return UserModel(id: user.id, email: user.email);
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  UserModel? getCurrentUser() {
    final user = _client.auth.currentUser;
    if (user == null) return null;
    return UserModel(id: user.id, email: user.email);
  }

  // ==================== USER PROFILE ====================
  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    final response = await _client
        .from('user_profiles')
        .select()
        .eq('user_id', userId)
        .limit(1);
    if (response is List && response.isNotEmpty) {
      return Map<String, dynamic>.from(response.first as Map);
    }
    return null;
  }

  Future<void> updateUserProfile(String userId, Map<String, dynamic> data) async {
    await _client.from('user_profiles').upsert({
      'user_id': userId,
      ...data,
    }, onConflict: 'user_id');
  }

  /// Calls the server-side `calculate_user_goals` RPC which reads from
  /// `user_profiles` and writes computed nutrition targets to `goals`.
  Future<void> calculateUserGoals(String userId) async {
    await _client.rpc(
      'calculate_user_goals',
      params: {'p_user_id': userId},
    );
  }

  // ==================== GOALS ====================
  Future<Map<String, dynamic>?> getUserGoals(String userId) async {
    final response = await _client
        .from('goals')
        .select()
        .eq('user_id', userId)
        .order('updated_at', ascending: false)
        .limit(1);
    if (response is List && response.isNotEmpty) {
      return Map<String, dynamic>.from(response.first as Map);
    }
    return null;
  }

  Future<void> updateGoals(String userId, Map<String, dynamic> data) async {
    await _client.from('goals').upsert({
      'user_id': userId,
      ...data,
      'updated_at': DateTime.now().toIso8601String(),
    }, onConflict: 'user_id');
  }

  // ==================== MEALS ====================
  Future<List<MealModel>> getMealsByDate(String userId, DateTime date) async {
    final dateStr = date.toIso8601String().split('T').first;
    final response = await _client
        .from('meals')
        .select('*, meal_items(*)')
        .eq('user_id', userId)
        .eq('date', dateStr)
        .order('created_at');
    return (response as List).map((e) => MealModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<MealModel> addMeal(Map<String, dynamic> mealData) async {
    final response = await _client.from('meals').insert(mealData).select().single();
    return MealModel.fromJson(response as Map<String, dynamic>);
  }

  Future<void> updateMeal(String mealId, Map<String, dynamic> data) async {
    await _client.from('meals').update(data).eq('id', mealId);
  }

  Future<void> deleteMeal(String mealId) async {
    await _client.from('meals').delete().eq('id', mealId);
  }

  Future<Map<String, dynamic>> addMealItem(Map<String, dynamic> itemData) async {
    final response = await _client.from('meal_items').insert(itemData).select().single();
    return response as Map<String, dynamic>;
  }

  Future<void> deleteMealItem(String itemId) async {
    await _client.from('meal_items').delete().eq('id', itemId);
  }

  Future<Map<String, dynamic>?> getMealById(String mealId) async {
    final response = await _client
        .from('meals')
        .select('*, meal_items(*)')
        .eq('id', mealId)
        .maybeSingle();
    return response as Map<String, dynamic>?;
  }

  /// Total calories consumed per date within [start, end] (inclusive). Key = 'yyyy-MM-dd'.
  Future<Map<String, int>> getCalorieTotalsByDateRange(
    String userId,
    DateTime start,
    DateTime end,
  ) async {
    final startStr = start.toIso8601String().split('T').first;
    final endStr = end.toIso8601String().split('T').first;
    final response = await _client
        .from('meals')
        .select('date, meal_items(calories)')
        .eq('user_id', userId)
        .gte('date', startStr)
        .lte('date', endStr);

    final totals = <String, int>{};
    for (final row in response as List) {
      final map = row as Map<String, dynamic>;
      final dateStr = map['date'] as String;
      // Count calories from the individual items (same source as home/tracker)
      // so the calendar always agrees with the other screens, even if the
      // denormalized `total_calories` column is stale.
      final items = (map['meal_items'] as List<dynamic>?) ?? const [];
      var dayCalories = 0;
      for (final item in items) {
        final im = item as Map<String, dynamic>;
        dayCalories += im['calories'] as int? ?? 0;
      }
      totals[dateStr] = (totals[dateStr] ?? 0) + dayCalories;
    }
    return totals;
  }

  // ==================== FOOD ITEMS ====================
  Future<List<FoodItemModel>> searchFoodItems(String query) async {
    final response = await _client
        .from('food_items')
        .select()
        .ilike('name', '%$query%')
        .limit(20);
    return (response as List).map((e) => FoodItemModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ==================== BARCODE ====================
  Future<BarcodeModel?> getProductByBarcode(String barcode) async {
    final response = await _client
        .from('barcode_products')
        .select()
        .eq('barcode', barcode)
        .maybeSingle();
    if (response == null) return null;
    return BarcodeModel.fromJson(response as Map<String, dynamic>);
  }

  Future<void> saveBarcodeProduct(Map<String, dynamic> data) async {
    await _client.from('barcode_products').upsert(data);
  }

  // ==================== FOOD SCANS ====================
  Future<ScanResultModel> saveScanResult(Map<String, dynamic> data) async {
    final response = await _client.from('food_scans').insert(data).select().single();
    return ScanResultModel.fromJson(response as Map<String, dynamic>);
  }

  Future<List<ScanResultModel>> getScanHistory(String userId) async {
    final response = await _client
        .from('food_scans')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    return (response as List).map((e) => ScanResultModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ==================== WATER ====================
  Future<List<WaterModel>> getWaterEntries(String userId, DateTime date) async {
    final dateStr = date.toIso8601String().split('T').first;
    final response = await _client
        .from('water_intake')
        .select()
        .eq('user_id', userId)
        .eq('date', dateStr);
    return (response as List).map((e) => WaterModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Total water consumed per date within [start, end] (inclusive). Key = 'yyyy-MM-dd'.
  Future<Map<String, int>> getWaterTotalsByDateRange(
    String userId,
    DateTime start,
    DateTime end,
  ) async {
    final startStr = start.toIso8601String().split('T').first;
    final endStr = end.toIso8601String().split('T').first;
    final response = await _client
        .from('water_intake')
        .select('date, amount_ml')
        .eq('user_id', userId)
        .gte('date', startStr)
        .lte('date', endStr);

    final totals = <String, int>{};
    for (final row in response as List) {
      final map = row as Map<String, dynamic>;
      final dateStr = map['date'] as String;
      totals[dateStr] = (totals[dateStr] ?? 0) + (map['amount_ml'] as int? ?? 0);
    }
    return totals;
  }

  Future<WaterModel> addWaterEntry(Map<String, dynamic> data) async {
    final userId = data['user_id'] as String;
    final date = data['date'] as String;
    final amount = data['amount_ml'] as int;
    final isSubtract = amount < 0;

    // Per-day record: if a row already exists for this user+date, accumulate.
    final existing = await _client
        .from('water_intake')
        .select()
        .eq('user_id', userId)
        .eq('date', date)
        .maybeSingle();

    if (existing != null) {
      final newTotal = ((existing['amount_ml'] as int? ?? 0) + amount)
          .clamp(0, 0x7FFFFFFF);
      final updated = await _client
          .from('water_intake')
          .update({'amount_ml': newTotal})
          .eq('id', existing['id'])
          .select()
          .single();
      return WaterModel.fromJson(updated as Map<String, dynamic>);
    }

    // No record yet and it's a subtract (negative): nothing to remove.
    if (isSubtract) {
      return WaterModel(
        id: '',
        userId: userId,
        date: DateTime.parse(date),
        amountMl: 0,
      );
    }

    final response = await _client.from('water_intake').insert(data).select().single();
    return WaterModel.fromJson(response as Map<String, dynamic>);
  }

  Future<void> deleteWaterEntry(String id) async {
    await _client.from('water_intake').delete().eq('id', id);
  }

  // ==================== WEIGHT ====================
  Future<List<WeightModel>> getWeightEntries(String userId) async {
    final response = await _client
        .from('weight_entries')
        .select()
        .eq('user_id', userId)
        .order('date', ascending: false);
    return (response as List).map((e) => WeightModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<WeightModel> addWeightEntry(Map<String, dynamic> data) async {
    final response = await _client.from('weight_entries').insert(data).select().single();
    return WeightModel.fromJson(response as Map<String, dynamic>);
  }

  // ==================== GAMIFICATION ====================
  Future<Map<String, dynamic>?> getGamification(String userId) async {
    final response = await _client
        .from('gamification')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return response as Map<String, dynamic>?;
  }

  Future<List<Map<String, dynamic>>> getAchievements(String userId) async {
    final response = await _client
        .from('achievements')
        .select()
        .eq('user_id', userId);
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Reads the aggregated counters for the signed-in user.
  ///
  /// The RPC is `SECURITY INVOKER`, so it can only ever see the caller's own
  /// rows, and it does all the counting in one round trip.
  Future<Map<String, dynamic>> computeGamificationStats() async {
    final response = await _client.rpc('compute_gamification_stats');
    if (response is Map) return Map<String, dynamic>.from(response);
    return const <String, dynamic>{};
  }

  /// Appends XP awards to the ledger.
  ///
  /// `ignoreDuplicates` turns the unique key on
  /// `(user_id, source, event_date)` into a no-op instead of an error, so
  /// re-running the evaluator on the same day is safe.
  Future<void> insertXpEvents(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    await _client.from('xp_events').upsert(
          rows,
          onConflict: 'user_id,source,event_date',
          ignoreDuplicates: true,
        );
  }

  /// Upserts badge progress, keyed by the badge slug.
  Future<void> upsertAchievements(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    await _client.from('achievements').upsert(rows, onConflict: 'user_id,badge');
  }

  Future<void> upsertGamification(Map<String, dynamic> data) async {
    await _client.from('gamification').upsert(data, onConflict: 'user_id');
  }

  /// Ranks players through the `get_leaderboard` RPC.
  ///
  /// The function is `SECURITY DEFINER` because `gamification` is readable only
  /// by its owner; it projects just rank, display name, avatar, XP, level, tier
  /// and streak.
  Future<List<Map<String, dynamic>>> getLeaderboard({
    String scope = 'global',
    int limit = 50,
  }) async {
    final response = await _client.rpc(
      'get_leaderboard',
      params: {'p_scope': scope, 'p_limit': limit},
    );
    if (response is! List) return const <Map<String, dynamic>>[];
    return response
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
  }

  // ==================== AI CHAT ====================
  Future<List<Map<String, dynamic>>> getChatHistory(String userId) async {
    final response = await _client
        .from('ai_chat_sessions')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(50);
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<void> saveChatMessage(Map<String, dynamic> data) async {
    await _client.from('ai_chat_sessions').insert(data);
  }

  // ==================== ANALYTICS ====================
  Future<Map<String, dynamic>> getDailyAnalytics(String userId, DateTime date) async {
    final dateStr = date.toIso8601String().split('T').first;
    
    final mealsResponse = await _client
        .from('meals')
        .select('total_calories')
        .eq('user_id', userId)
        .eq('date', dateStr);
    
    final waterResponse = await _client
        .from('water_intake')
        .select('amount_ml')
        .eq('user_id', userId)
        .eq('date', dateStr);

    final totalCalories = (mealsResponse as List).fold<int>(0, (sum, meal) => sum + (meal['total_calories'] as int? ?? 0));
    final totalWater = (waterResponse as List).fold<int>(0, (sum, w) => sum + (w['amount_ml'] as int? ?? 0));

    return {
      'total_calories': totalCalories,
      'total_water_ml': totalWater,
    };
  }

  // ==================== SUBSCRIPTION ====================
  Future<SubscriptionModel?> getSubscription(String userId) async {
    final response = await _client
        .from('subscriptions')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (response == null) return null;
    return SubscriptionModel.fromJson(response as Map<String, dynamic>);
  }

  Future<void> saveSubscription(Map<String, dynamic> data) async {
    // `user_id` is UNIQUE on public.subscriptions; without onConflict the
    // upsert targets the primary key and a repeat purchase would hit a
    // unique-violation instead of updating the existing row.
    await _client.from('subscriptions').upsert(data, onConflict: 'user_id');
  }

  // ==================== NOTIFICATIONS ====================
  Future<List<Map<String, dynamic>>> getNotificationSettings(String userId) async {
    final response = await _client
        .from('notifications')
        .select()
        .eq('user_id', userId);
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<void> toggleNotification(String notificationId, bool isEnabled) async {
    await _client
        .from('notifications')
        .update({'is_enabled': isEnabled})
        .eq('id', notificationId);
  }
}
