import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'core/build_environment.dart';
import 'core/stage_api.dart';

class TacetDiscordsApp extends StatelessWidget {
  const TacetDiscordsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tacet Discords V3',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xffb6a16d),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xff101318),
      ),
      home: const InitializationScreen(),
    );
  }
}

class InitializationScreen extends StatefulWidget {
  const InitializationScreen({super.key});

  @override
  State<InitializationScreen> createState() => _InitializationScreenState();
}

class _InitializationScreenState extends State<InitializationScreen> {
  final _origin = BuildEnvironment.origin;
  http.Client? _client;
  String _status = 'Backend disconnected';
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    if (_origin != null) _check();
  }

  Future<void> _check() async {
    if (_origin == null || _checking) return;
    setState(() { _checking = true; _status = 'Checking isolated backend…'; });
    final client = http.Client();
    _client = client;
    var ready = false;
    try {
      ready = await StageApi(origin: _origin, client: client).health();
    } catch (_) {
      // Deliberately do not fall back to any other endpoint.
    } finally {
      client.close();
      _client = null;
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _status = ready ? 'Staging database ready' : 'Isolated backend unavailable';
    });
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('TACET DISCORDS / V3', style: theme.textTheme.labelLarge?.copyWith(
                    letterSpacing: 2, color: theme.colorScheme.primary,
                  )),
                  const SizedBox(height: 24),
                  const Icon(Icons.developer_mode, size: 48),
                  const SizedBox(height: 16),
                  Text('Flutter foundation', style: theme.textTheme.headlineMedium),
                  const SizedBox(height: 12),
                  Text(BuildEnvironment.milestone, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 20),
                  Card(child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Development build'),
                        const SizedBox(height: 8),
                        Text(_status),
                        const SizedBox(height: 8),
                        const Text('Local test environment only. No production access, scanning or submissions from this client yet.'),
                        if (_origin != null) ...[
                          const SizedBox(height: 12),
                          Text(_origin.toString()),
                          TextButton(onPressed: _checking ? null : _check, child: const Text('Retry connection')),
                        ],
                      ],
                    ),
                  )),
                  const SizedBox(height: 16),
                  Text('Web and Android • Shared Flutter codebase', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
