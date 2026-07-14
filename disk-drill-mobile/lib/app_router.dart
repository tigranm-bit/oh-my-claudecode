import 'package:flutter/material.dart';
import 'package:snap_rescue/models/recoverable_item.dart';

import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';
import 'screens/scan_progress_screen.dart';
import 'screens/results_screen.dart';
import 'screens/item_detail_screen.dart';
import 'screens/recovery_screen.dart';

/// Named route constants for the six SnapRescue screens.
class AppRoutes {
  const AppRoutes._();

  static const String onboarding = '/onboarding';
  static const String home = '/home';
  static const String scan = '/scan';
  static const String results = '/results';
  static const String itemDetail = '/item-detail';
  static const String recovery = '/recovery';
}

/// Central route factory. Screens that need typed arguments read them from
/// [RouteSettings.arguments] here so callers stay decoupled from constructors.
class AppRouter {
  const AppRouter._();

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppRoutes.onboarding:
        return _page(const OnboardingScreen(), settings);
      case AppRoutes.home:
        return _page(const HomeScreen(), settings);
      case AppRoutes.scan:
        return _page(const ScanProgressScreen(), settings);
      case AppRoutes.results:
        return _page(const ResultsScreen(), settings);
      case AppRoutes.itemDetail:
        final item = settings.arguments;
        if (item is! RecoverableItem) {
          return _errorRoute('Item detail requires a RecoverableItem argument.');
        }
        return _page(ItemDetailScreen(item: item), settings);
      case AppRoutes.recovery:
        final args = settings.arguments;
        if (args is! List<RecoverableItem>) {
          return _errorRoute('Recovery requires a List<RecoverableItem>.');
        }
        return _page(RecoveryScreen(items: args), settings);
      default:
        return _errorRoute('No route defined for ${settings.name}.');
    }
  }

  static MaterialPageRoute<dynamic> _page(Widget child, RouteSettings settings) {
    return MaterialPageRoute<dynamic>(
      builder: (_) => child,
      settings: settings,
    );
  }

  static MaterialPageRoute<dynamic> _errorRoute(String message) {
    return MaterialPageRoute<dynamic>(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Navigation error')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(child: Text(message, textAlign: TextAlign.center)),
        ),
      ),
    );
  }
}
