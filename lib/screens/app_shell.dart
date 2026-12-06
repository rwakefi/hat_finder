import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_breakpoints.dart';
import '../services/fit_profile_store.dart';
import '../widgets/moon_ridge_bottom_nav.dart';
import '../widgets/web_content_scope.dart';
import 'hat_input_screen.dart';
import 'head_shape_screen.dart';
import 'home_screen.dart';
import 'saved_hats_screen.dart';
import 'shop_webview_screen.dart';
import '../theme/app_colors.dart';

/// Root shell with persistent bottom navigation (Hero Top home + tab sections).
class AppShell extends StatefulWidget {
  AppShell({Key? key}) : super(key: key ?? _navKey);

  static final GlobalKey _navKey = GlobalKey();

  static const int homeTab = 0;
  static const int findTab = 1;
  static const int savedTab = 2;
  static const int shopTab = 3;

  /// Reached from Home rather than the tab bar.
  static const int fitQuizPage = 4;
  static const int eventsPage = 5;
  static const int _pageCount = 6;

  /// Pops overlay routes and switches the shell tab (e.g. from results).
  static void navigateToTab(int index) {
    final state = _navKey.currentState;
    if (state is _AppShellState) {
      state.selectTab(index);
    }
  }

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  int _hatInputSession = 0;
  final Set<int> _visitedTabs = {0};
  final Set<int> _deferredTabs = {};

  static const Set<int> _webViewTabs = {AppShell.shopTab, AppShell.eventsPage};
  static const _darkSurfaceOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
  );
  static const _lightSurfaceOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
  );

  @override
  void initState() {
    super.initState();
    FitProfileStore.current.addListener(_onFitProfileChanged);
    FitProfileStore.load();
  }

  @override
  void dispose() {
    FitProfileStore.current.removeListener(_onFitProfileChanged);
    super.dispose();
  }

  void _onFitProfileChanged() {
    if (mounted) setState(() {});
  }

  void selectTab(int index) => _selectTab(index);

  void _selectTab(int index) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.popUntil((route) => route.isFirst);
    }

    final shouldDeferTabBuild =
        !_visitedTabs.contains(index) && _webViewTabs.contains(index);
    setState(() {
      if (index == 0) {
        // Home abandons the in-progress wizard — fresh session next visit.
        _hatInputSession++;
      }
      _selectedIndex = index;
      if (shouldDeferTabBuild) {
        _deferredTabs.add(index);
      } else {
        _visitedTabs.add(index);
      }
    });

    if (shouldDeferTabBuild) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _deferredTabs.remove(index);
          _visitedTabs.add(index);
        });
      });
    }
  }

  Widget _buildTab(int index) {
    if (!_visitedTabs.contains(index)) {
      return _deferredTabs.contains(index)
          ? const _DeferredTabLoadingView()
          : const SizedBox.shrink();
    }

    return switch (index) {
      AppShell.homeTab => HomeScreen(
          onFindHat: () => _selectTab(AppShell.findTab),
          onFitGuide: () => _selectTab(AppShell.fitQuizPage),
          onShop: () => _selectTab(AppShell.shopTab),
          onEvents: () => _selectTab(AppShell.eventsPage),
        ),
      AppShell.findTab => HatInputScreen(
          key: ValueKey('hat-input-$_hatInputSession'),
          headShapeProfile: FitProfileStore.current.value?.shape,
          headMeasurementProfile: FitProfileStore.current.value?.measurement,
          onExit: () => _selectTab(AppShell.homeTab),
        ),
      AppShell.savedTab => SavedHatsScreen(
          onFindHats: () => _selectTab(AppShell.findTab),
        ),
      AppShell.shopTab => ShopWebViewScreen(
          onBack: () => _selectTab(AppShell.homeTab),
        ),
      AppShell.fitQuizPage => const HeadShapeScreen(),
      AppShell.eventsPage => ShopWebViewScreen(
          url: 'https://moonridgecompany.com/pages/book-moonridge',
          title: 'Events / Connect',
          onBack: () => _selectTab(AppShell.homeTab),
          hideHeaderFooter: true,
          selectedIndex: AppShell.eventsPage,
        ),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final useTopNav = AppBreakpoints.useWebTopNavigation(context);
    final nav = MoonRidgeBottomNav(
      selectedIndex: _selectedIndex,
      layout: useTopNav ? AppNavLayout.top : AppNavLayout.bottom,
      onSelected: (index) {
        _selectTab(index);
      },
    );

    final content = WebContentScope(
      child: IndexedStack(
        index: _selectedIndex,
        children: List.generate(AppShell._pageCount, _buildTab),
      ),
    );
    final safeContent = !kIsWeb && _selectedIndex != 0
        ? SafeArea(
            bottom: false,
            child: content,
          )
        : content;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _selectedIndex == 0
          ? _darkSurfaceOverlayStyle
          : _lightSurfaceOverlayStyle,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Column(
          children: [
            if (useTopNav) nav,
            Expanded(child: safeContent),
            if (!useTopNav) nav,
          ],
        ),
      ),
    );
  }
}

class _DeferredTabLoadingView extends StatelessWidget {
  const _DeferredTabLoadingView();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.surface,
      child: Center(
        child: CircularProgressIndicator(
          color: AppColors.turquoise,
        ),
      ),
    );
  }
}
