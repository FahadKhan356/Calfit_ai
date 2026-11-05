import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/notification_setting_model.dart';
import '../../domain/repositories/notification_repository.dart';
import '../../../../core/utils/app_error_formatter.dart';

// ── Events ──
abstract class NotificationsEvent extends Equatable {
  const NotificationsEvent();
  @override
  List<Object?> get props => [];
}

class LoadNotificationSettings extends NotificationsEvent {
  const LoadNotificationSettings(this.userId);
  final String userId;
  @override
  List<Object?> get props => [userId];
}

class ToggleNotification extends NotificationsEvent {
  const ToggleNotification(this.notificationId, this.isEnabled, this.userId);
  final String notificationId;
  final bool isEnabled;
  final String userId;
  @override
  List<Object?> get props => [notificationId, isEnabled, userId];
}

// ── States ──
abstract class NotificationsState extends Equatable {
  const NotificationsState();
  @override
  List<Object?> get props => [];
}

class NotificationsInitial extends NotificationsState {}

class NotificationsLoading extends NotificationsState {}

class NotificationSettingsLoaded extends NotificationsState {
  const NotificationSettingsLoaded(this.settings);
  final List<NotificationSettingModel> settings;
  @override
  List<Object?> get props => [settings];
}

class NotificationsError extends NotificationsState {
  const NotificationsError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

// ── BLoC ──
class NotificationsBloc extends Bloc<NotificationsEvent, NotificationsState> {

  NotificationsBloc({required NotificationRepository notificationRepository})
      : _notificationRepository = notificationRepository,
        super(NotificationsInitial()) {
    on<LoadNotificationSettings>(_onLoadNotificationSettings);
    on<ToggleNotification>(_onToggleNotification);
  }
  final NotificationRepository _notificationRepository;

  Future<void> _onLoadNotificationSettings(LoadNotificationSettings event, Emitter<NotificationsState> emit) async {
    emit(NotificationsLoading());
    try {
      final settings = await _notificationRepository.getNotificationSettings(event.userId);
      emit(NotificationSettingsLoaded(settings));
    } catch (e) {
      emit(NotificationsError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onToggleNotification(ToggleNotification event, Emitter<NotificationsState> emit) async {
    try {
      await _notificationRepository.toggleNotification(event.notificationId, event.isEnabled);
      // Reload settings
      final settings = await _notificationRepository.getNotificationSettings(event.userId);
      emit(NotificationSettingsLoaded(settings));
    } catch (e) {
      emit(NotificationsError(AppErrorFormatter.format(e)));
    }
  }
}