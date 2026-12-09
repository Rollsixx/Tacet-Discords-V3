import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'core/router.dart';
import 'core/build_environment.dart';
import 'core/data/app_data.dart';
import 'design/tacet_theme.dart';

class TacetDiscordsApp extends StatefulWidget {
  const TacetDiscordsApp({super.key, this.initialLocation});
  final String? initialLocation;

  @override
  State<TacetDiscordsApp> createState() => _TacetDiscordsAppState();
}

class _TacetDiscordsAppState extends State<TacetDiscordsApp> {
  late final GoRouter _router = createTacetRouter(initialLocation: widget.initialLocation);

  late final AppData? _data = AppData.fromOrigin(BuildEnvironment.origin);

  @override
  void dispose() {
    _data?.dispose();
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
    builder: (context, child) => AppDataScope(data: _data, child: child!),
  );
}
