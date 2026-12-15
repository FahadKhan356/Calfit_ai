import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/routes.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/theme/cf_tokens.dart';
import '../../../../core/utils/app_error_formatter.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../bloc/onboarding_bloc.dart';
import '../bloc/onboarding_event.dart';
import '../bloc/onboarding_state.dart';
import '../widgets/activity_diet_step.dart';
import '../widgets/goal_step.dart';
import '../widgets/metrics_step.dart';
import '../widgets/onboarding_background.dart';
import '../widgets/onboarding_progress_bar.dart';
import '../widgets/target_timeline_step.dart';

/// Main 4-step Onboarding & Personalization Flow.
///
/// - Step 1: Primary Goal Selection
/// - Step 2: Biological Metrics (age, gender, height, weight)
/// - Step 3: Target & Timeline (target weight, pace, date)
/// - Step 4: Activity & Diet Preference
class OnboardingFlowScreen extends StatefulWidget {
  const OnboardingFlowScreen({super.key});

  @override
  State<OnboardingFlowScreen> createState() => _OnboardingFlowScreenState();
}

class _OnboardingFlowScreenState extends State<OnboardingFlowScreen> {
  final PageController _pageController = PageController();
  late final OnboardingBloc _onboardingBloc = sl<OnboardingBloc>();

  bool _isSubmitting = false;
  Map<String, dynamic> _formData = {};

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToPage(int index) {
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    return BlocProvider.value(
      value: _onboardingBloc,
      child: BlocListener<OnboardingBloc, OnboardingState>(
        listener: (context, state) {
          if (state is OnboardingStepState) {
            setState(() {
              _formData = Map<String, dynamic>.from(state.formData);
            });
            _goToPage(state.stepIndex);
          } else if (state is OnboardingSubmitting) {
            setState(() => _isSubmitting = true);
          } else if (state is OnboardingSuccess) {
            setState(() => _isSubmitting = false);
            final currentUser = Supabase.instance.client.auth.currentUser;
            if (currentUser != null) {
              context.go(AppRoutes.welcome);
            } else {
              context.go(AppRoutes.signup);
            }
          } else if (state is OnboardingFailure) {
            setState(() => _isSubmitting = false);
            AppErrorFormatter.showFloatingSnackBar(
              context,
              error: state.errorMessage,
            );
          }
        },
        child: BlocBuilder<OnboardingBloc, OnboardingState>(
          builder: (context, state) {
            final stepIndex = state is OnboardingStepState
                ? state.stepIndex
                : state is OnboardingInitial
                    ? state.stepIndex
                    : 0;

            return PopScope(
              canPop: stepIndex == 0,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && stepIndex > 0) {
                  _onboardingBloc.add(const PreviousStepRequested());
                }
              },
              child: Scaffold(
                backgroundColor: c.bg,
                body: Stack(
                  children: [
                    const OnboardingBackground(),
                    SafeArea(
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              CF.pagePad,
                              14,
                              CF.pagePad,
                              12,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const CFLogo(size: 28),
                                CFLabel(
                                  'STEP ${stepIndex + 1} OF 4',
                                  color: c.accentText,
                                  size: 11,
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              CF.pagePad,
                              0,
                              CF.pagePad,
                              8,
                            ),
                            child: OnboardingProgressBar(
                              stepIndex: stepIndex,
                              totalSteps: 4,
                            ),
                          ),
                          Expanded(
                            child: PageView.builder(
                              controller: _pageController,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: 4,
                              itemBuilder: (context, index) => _buildStep(index),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStep(int index) {
    switch (index) {
      case 0:
        return GoalStep(
          initialGoal: _formData['goal_type'] as String?,
          onContinue: (data) => _onboardingBloc.add(
            NextStepRequested(stepData: data),
          ),
        );
      case 1:
        return MetricsStep(
          initialData: _formData,
          onBack: () => _onboardingBloc.add(const PreviousStepRequested()),
          onContinue: (data) => _onboardingBloc.add(
            NextStepRequested(stepData: data),
          ),
        );
      case 2:
        return TargetTimelineStep(
          initialData: _formData,
          onBack: () => _onboardingBloc.add(const PreviousStepRequested()),
          onContinue: (data) => _onboardingBloc.add(
            NextStepRequested(stepData: data),
          ),
        );
      case 3:
        return ActivityDietStep(
          initialData: _formData,
          isSubmitting: _isSubmitting,
          onBack: () => _onboardingBloc.add(const PreviousStepRequested()),
          onSubmit: (data) {
            _onboardingBloc
              ..add(NextStepRequested(stepData: data))
              ..add(const SubmitOnboardingRequested());
          },
        );
      default:
        return const SizedBox.shrink();
    }
  }
}
