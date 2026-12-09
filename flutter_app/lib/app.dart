import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'core/router.dart';
import 'design/tacet_theme.dart';

class TacetDiscordsApp extends StatefulWidget {
  const TacetDiscordsApp({super.key, this.initialLocation});
  final String? initialLocation;

  @override
  State<TacetDiscordsApp> createState() => _TacetDiscordsAppState();
}

class _TacetDiscordsAppState extends State<TacetDiscordsApp> {
  late final GoRouter _router = createTacetRouter(initialLocation: widget.initialLocation);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Tacet Discords | Wuthering Waves Builds',
    debugShowCheckedModeBanner: false,
    theme: TacetTheme.dark(),
    darkTheme: TacetTheme.dark(),
    themeMode: ThemeMode.dark,
    routerConfig: _router,
  );
}
