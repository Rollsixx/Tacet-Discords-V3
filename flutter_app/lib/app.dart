import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'core/router.dart';
import 'core/build_environment.dart';
import 'core/data/app_data.dart';
import 'design/tacet_theme.dart';

class TacetDiscordsApp extends StatefulWidget {
  const TacetDiscordsApp({super.key, this.initialLocation, this.showStartupBranding = false});
  final String? initialLocation;
  final bool showStartupBranding;

  @override
  State<TacetDiscordsApp> createState() => _TacetDiscordsAppState();
}

class _TacetDiscordsAppState extends State<TacetDiscordsApp> {
  late final GoRouter _router = createTacetRouter(initialLocation: widget.initialLocation);

  late final AppData? _data = AppData.fromOrigin(BuildEnvironment.origin);

  Timer? _brandingTimer;
  late bool _branding = widget.showStartupBranding;

  @override
  void initState() {
    super.initState();
    if (_branding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        debugPrint('TACET_STARTUP_FRAME:visible');
        _brandingTimer = Timer(const Duration(milliseconds: 900), () {
          if (!mounted) return;
          setState(() => _branding = false);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && !_branding) debugPrint('TACET_STARTUP_FRAME:dismissed');
          });
        });
      });
    }
  }

  @override
  void dispose() {
    _brandingTimer?.cancel();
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
    builder: (context, child) => AppDataScope(data: _data, child: Stack(fit: StackFit.expand, children: [
      child!,
      if (_branding) const _StartupBranding(),
    ])),
  );
}

class _StartupBranding extends StatelessWidget {
  const _StartupBranding();

  @override
  Widget build(BuildContext context) => Material(
    key: const ValueKey('startup-branding'),
    color: TacetTokens.background,
    child: SafeArea(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Image.asset('assets/branding/tacet-logo.png', width: 100, height: 100, fit: BoxFit.contain),
      const SizedBox(height: 14),
      const Text('TACET DISCORDS', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 2)),
      const SizedBox(height: 6),
      const Text('V3 / DEVELOPMENT', style: TextStyle(color: TacetTokens.accent, fontSize: 11, letterSpacing: 1.6)),
    ]))),
  );
}
