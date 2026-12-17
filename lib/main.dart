import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/state/taraz_controller.dart';
import 'core/theme/taraz_theme.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/more/more_screen.dart';
import 'features/onboarding/lock_screen.dart';
import 'features/onboarding/onboarding_wizard.dart';
import 'features/reports/reports_screen.dart';
import 'features/sms/sms_hub_sheet.dart';
import 'features/transactions/quick_add_sheet.dart';
import 'features/transactions/transactions_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TarazApp());
}

class TarazApp extends StatefulWidget {
  final TarazController? controller;
  const TarazApp({super.key, this.controller});

  @override
  State<TarazApp> createState() => _TarazAppState();
}

class _TarazAppState extends State<TarazApp> with WidgetsBindingObserver {
  late final TarazController _ctrl;
  bool _ownsController = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.controller != null) {
      _ctrl = widget.controller!;
    } else {
      _ctrl = TarazController();
      _ownsController = true;
    }
    _ctrl.initialize();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _ctrl.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      _ctrl.onAppResumed();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_ownsController) {
      _ctrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        return MaterialApp(
          title: 'تراز',
          debugShowCheckedModeBanner: false,
          locale: const Locale('fa', 'IR'),
          supportedLocales: const [Locale('fa', 'IR')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: TarazTheme.light(),
          darkTheme: TarazTheme.dark(),
          themeMode: _ctrl.themeMode,
          home: _TarazShell(controller: _ctrl),
        );
      },
    );
  }
}

class _TarazShell extends StatefulWidget {
  final TarazController controller;
  const _TarazShell({required this.controller});

  @override
  State<_TarazShell> createState() => _TarazShellState();
}

class _TarazShellState extends State<_TarazShell> {
  String? _handledSharedText;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;

    if (!ctrl.initialized) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('در حال آماده‌سازی تراز...', style: TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
    }

    if (ctrl.isLocked) {
      return LockScreen(controller: ctrl);
    }

    if (!ctrl.state.settings.onboardingDone) {
      return OnboardingWizard(controller: ctrl);
    }

    // Handle incoming shared bank SMS from Android Share Sheet
    final shared = ctrl.pendingSharedText;
    if (shared != null && shared.isNotEmpty && shared != _handledSharedText) {
      _handledSharedText = shared;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ctrl.clearPendingSharedText();
        if (mounted) {
          showSmsHubSheet(context, ctrl, initialPaste: shared);
        }
      });
    }

    final screens = <Widget>[
      DashboardScreen(controller: ctrl),
      TransactionsScreen(controller: ctrl),
      ReportsScreen(controller: ctrl),
      MoreScreen(controller: ctrl),
    ];

    return PopScope(
      canPop: ctrl.tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && ctrl.tabIndex != 0) {
          ctrl.setTabIndex(0);
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            IndexedStack(
              index: ctrl.tabIndex,
              children: screens,
            ),
            if (ctrl.canUndo)
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Material(
                  elevation: 6,
                  borderRadius: BorderRadius.circular(14),
                  color: const Color(0xFF1C2B45),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            ctrl.undoLabel ?? 'انجام شد',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ),
                        TextButton(
                          onPressed: ctrl.undoLastChange,
                          child: const Text('↶ بازگردانی',
                              style: TextStyle(color: Color(0xFF7FB3FF), fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => showQuickAddSheet(context, ctrl),
          icon: const Icon(Icons.add_rounded),
          label: const Text('ثبت سریع'),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: ctrl.tabIndex,
          onDestinationSelected: ctrl.setTabIndex,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'خانه'),
            NavigationDestination(icon: Icon(Icons.swap_horiz_rounded), label: 'تراکنش‌ها'),
            NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'گزارش'),
            NavigationDestination(icon: Icon(Icons.grid_view_rounded), label: 'بیشتر'),
          ],
        ),
      ),
    );
  }
}
