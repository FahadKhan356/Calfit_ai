import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/user_profile_model.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../../../core/utils/app_error_formatter.dart';

// ── Events ──
abstract class ProfileEvent extends Equatable {
  const ProfileEvent();
  @override
  List<Object?> get props => [];
}

class LoadProfile extends ProfileEvent {
  const LoadProfile(this.userId);
  final String userId;
  @override
  List<Object?> get props => [userId];
}

class UpdateProfile extends ProfileEvent {
  const UpdateProfile(this.updatedUser);
  final UserProfileModel updatedUser;
  @override
  List<Object?> get props => [updatedUser];
}

class UpdateProfileField extends ProfileEvent {
  const UpdateProfileField(this.fields);
  final Map<String, dynamic> fields;
  @override
  List<Object?> get props => [fields];
}

/// Re-runs the FitnessCalculator using the user's current metrics and updates
/// the `goals` table so dashboard targets update immediately.
class RecalculateGoals extends ProfileEvent {
  const RecalculateGoals(this.user);
  final UserProfileModel user;
  @override
  List<Object?> get props => [user];
}

// ── States ──
abstract class ProfileState extends Equatable {
  const ProfileState();
  @override
  List<Object?> get props => [];
}

class ProfileInitial extends ProfileState {}

class ProfileLoading extends ProfileState {}

class ProfileLoaded extends ProfileState {
  const ProfileLoaded(this.user);
  final UserProfileModel user;
  @override
  List<Object?> get props => [user];
}

class ProfileError extends ProfileState {
  const ProfileError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

// ── BLoC ──
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {

  ProfileBloc({required ProfileRepository profileRepository})
      : _profileRepository = profileRepository,
        super(ProfileInitial()) {
    on<LoadProfile>(_onLoadProfile);
    on<UpdateProfile>(_onUpdateProfile);
    on<UpdateProfileField>(_onUpdateProfileField);
    on<RecalculateGoals>(_onRecalculateGoals);
  }
  final ProfileRepository _profileRepository;

  Future<void> _onLoadProfile(LoadProfile event, Emitter<ProfileState> emit) async {
    emit(ProfileLoading());
    try {
      final user = await _profileRepository.fetchUserProfile(event.userId);
      emit(ProfileLoaded(user));
    } catch (e) {
      emit(ProfileError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onUpdateProfile(UpdateProfile event, Emitter<ProfileState> emit) async {
    try {
      final updatedUser = await _profileRepository.updateUserProfile(event.updatedUser);
      emit(ProfileLoaded(updatedUser));
    } catch (e) {
      emit(ProfileError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onUpdateProfileField(UpdateProfileField event, Emitter<ProfileState> emit) async {
    // Only works if we already have the profile loaded
    final currentState = state;
    if (currentState is ProfileLoaded) {
      final updated = currentState.user.copyWith(
        name: event.fields['name'] as String?,
        age: event.fields['age'] as int?,
        gender: event.fields['gender'] as String?,
        heightCm: (event.fields['height_cm'] as num?)?.toDouble(),
        weightKg: (event.fields['weight_kg'] as num?)?.toDouble(),
        goalWeightKg: (event.fields['goal_weight_kg'] as num?)?.toDouble(),
        activityLevel: event.fields['activity_level'] as String?,
        goalType: event.fields['goal_type'] as String?,
        dietPreference: event.fields['diet_preference'] as String?,
        workoutFrequency: event.fields['workout_frequency'] as int?,
        bio: event.fields['bio'] as String?,
        avatarUrl: event.fields['avatar_url'] as String?,
      );

      try {
        // Persist the updated profile, then recalculate goals so dashboard targets update.
        final saved = await _profileRepository.updateUserProfile(updated);
        final recalculated = await _profileRepository.recalculateGoals(saved);
        emit(ProfileLoaded(recalculated));
      } catch (e) {
        emit(ProfileLoaded(currentState.user)); // revert to previous state
      }
    }
  }

  Future<void> _onRecalculateGoals(
    RecalculateGoals event,
    Emitter<ProfileState> emit,
  ) async {
    final currentState = state;
    if (currentState is ProfileLoaded) {
      try {
        final updated = await _profileRepository.recalculateGoals(event.user);
        emit(ProfileLoaded(updated));
      } catch (e) {
        emit(ProfileLoaded(currentState.user)); // revert to previous state
      }
    }
  }
}