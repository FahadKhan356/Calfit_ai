import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/domain/entities/user_entity.dart';
import '../../../../core/domain/repositories/auth_repository.dart';
import '../../../../core/domain/usecases/all_usecases.dart';
import '../../../../core/utils/app_error_formatter.dart';

// Events
abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class SignInRequested extends AuthEvent {
  const SignInRequested(this.email, this.password);
  final String email;
  final String password;
}

class SignUpRequested extends AuthEvent {
  const SignUpRequested(this.email, this.password);
  final String email;
  final String password;
}

class SignOutRequested extends AuthEvent {}

class AuthCheckRequested extends AuthEvent {}

// States
abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthInitial extends AuthState {}

class AuthLoading extends AuthState {}

class Authenticated extends AuthState {
  const Authenticated(this.user);
  final UserEntity user;
  @override
  List<Object?> get props => [user];
}

class Unauthenticated extends AuthState {}

class AuthError extends AuthState {
  const AuthError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

// BLoC
class AuthBloc extends Bloc<AuthEvent, AuthState> {

  AuthBloc({
    required SignInWithEmailUseCase signIn,
    required SignUpWithEmailUseCase signUp,
    required AuthRepository authRepository,
  })  : _signIn = signIn,
        _signUp = signUp,
        _authRepository = authRepository,
        super(AuthInitial()) {
    on<SignInRequested>(_onSignInRequested);
    on<SignUpRequested>(_onSignUpRequested);
    on<SignOutRequested>(_onSignOutRequested);
    on<AuthCheckRequested>(_onAuthCheckRequested);
  }
  final SignInWithEmailUseCase _signIn;
  final SignUpWithEmailUseCase _signUp;
  final AuthRepository _authRepository;

  Future<void> _onSignInRequested(SignInRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final user = await _signIn(event.email, event.password);
      // Ensure any locally-saved onboarding is synced to server and cached
      try {
        await _authRepository.syncLocalOnboarding(user.id);
      } catch (_) {}

      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onSignUpRequested(SignUpRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final user = await _signUp(event.email, event.password);
      try {
        await _authRepository.syncLocalOnboarding(user.id);
      } catch (_) {}

      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onSignOutRequested(SignOutRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      await _authRepository.signOut();
      emit(Unauthenticated());
    } catch (e) {
      emit(AuthError(AppErrorFormatter.format(e)));
    }
  }

  Future<void> _onAuthCheckRequested(AuthCheckRequested event, Emitter<AuthState> emit) async {
    final user = _authRepository.getCurrentUser();
    if (user != null) {
      emit(Authenticated(user));
    } else {
      emit(Unauthenticated());
    }
  }
}