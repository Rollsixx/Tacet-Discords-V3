import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../design/tacet_theme.dart';
import '../features/shell/tacet_shell.dart';
import '../features/shell/shell_pages.dart';
import '../features/profiles/profiles_page.dart';
import '../features/leaderboards/leaderboards_page.dart';
import '../features/hof/hof_page.dart';
import '../features/hof/hof_overlay.dart';
import '../features/scanner/scanner_page.dart';
import 'destinations.dart';

GoRouter createTacetRouter({String? initialLocation}) => GoRouter(
  initialLocation: initialLocation,
  overridePlatformDefaultLocation: initialLocation != null,
  routes: [
    ShellRoute(
      builder: (context, state, child) => TacetShell(path: state.uri.path, child: child),
      routes: [
        GoRoute(path: '/', pageBuilder: (context, state) => _page(state, const HomeShellPage())),
        GoRoute(path: '/profiles', pageBuilder: (context,state)=>_page(state,ProfilesPage(key:ValueKey(state.uri.toString()),uri:state.uri))),
        GoRoute(path: '/leaderboards', pageBuilder: (context,state)=>_page(state,LeaderboardsPage(uri:state.uri))),
        GoRoute(path: '/hall-of-fame', pageBuilder: (context,state)=>_page(state,HofPageView(key:ValueKey(state.uri.toString()),uri:state.uri))),
        GoRoute(path: '/import', pageBuilder: (context,state)=>_page(state,const ScannerPage())),
        for (final entry in routeContent.entries.where((entry)=>entry.key!='/profiles'&&entry.key!='/leaderboards'&&entry.key!='/hall-of-fame'&&entry.key!='/import'))
          GoRoute(path: entry.key, pageBuilder: (context, state) => _page(state,
            PlannedShellPage(content: entry.value, uri: state.uri))),
      ],
    ),
    GoRoute(path: '/hall-of-fame/overlay', pageBuilder: (context, state) => _page(state, HofOverlayView(key:ValueKey(state.uri.toString()),uri:state.uri))),
  ],
  errorBuilder: (context, state) => const NotFoundShellPage(),
);

CustomTransitionPage<void> _page(GoRouterState state, Widget child) => CustomTransitionPage<void>(
  key: state.pageKey,
  child: child,
  transitionDuration: TacetTokens.transition,
  reverseTransitionDuration: TacetTokens.transition,
  transitionsBuilder: (context, animation, secondaryAnimation, child) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return child;
    return FadeTransition(opacity: animation.drive(CurveTween(curve: Curves.easeOut)), child: child);
  },
);
