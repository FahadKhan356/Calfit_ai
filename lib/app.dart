import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'core/config/routes.dart';
import 'core/di/service_locator.dart';
import 'core/theme/theme_controller.dart';
import 'shared/theme/app_theme.dart';

class FitFuelApp extends StatelessWidget {
  const FitFuelApp({Key? key}) : super(key: key);

  static const double _minDesignWidth = 388.0;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
        providers: blocProviders,
        child: ListenableBuilder(
          listenable: AppThemeController.instance,
          builder: (context, _) => MaterialApp.router(
            title: 'FITFUEL AI',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: AppThemeController.instance.themeMode,
            routerConfig: goRouter,
            builder: (context, child) {
              if (child == null) return const SizedBox.shrink();
              final mq = MediaQuery.of(context);
              if (mq.size.width <= 0 || mq.size.height <= 0) {
                return child;
              }

              // Clamp OS-level font scaling so large Android system font settings
              // never cause RenderFlex overflows across cards and rows.
              final clampedTextScale =
                  mq.textScaler.scale(1.0).clamp(0.85, 1.0);

              // On narrower Android viewports (< 388dp), proportionally scale the
              // logical canvas so every screen adapts seamlessly without overflow.
              if (mq.size.width < _minDesignWidth) {
                final scale = mq.size.width / _minDesignWidth;
                final scaledHeight = mq.size.height / scale;
                final scaledMq = mq.copyWith(
                  size: Size(_minDesignWidth, scaledHeight),
                  textScaler: TextScaler.linear(clampedTextScale),
                  padding: mq.padding / scale,
                  viewPadding: mq.viewPadding / scale,
                  viewInsets: mq.viewInsets / scale,
                );
                return FittedBox(
                  fit: BoxFit.fill,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: _minDesignWidth,
                    height: scaledHeight,
                    child: MediaQuery(
                      data: scaledMq,
                      child: child,
                    ),
                  ),
                );
              }

              return MediaQuery(
                data: mq.copyWith(
                  textScaler: TextScaler.linear(clampedTextScale),
                ),
                child: child,
              );
            },
          ),
        ),
      );
}
