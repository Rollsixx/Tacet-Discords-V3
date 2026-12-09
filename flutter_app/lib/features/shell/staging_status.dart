import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../core/build_environment.dart';
import '../../core/stage_api.dart';
import '../../design/tacet_theme.dart';

class StagingStatus extends StatefulWidget {
  const StagingStatus({super.key});
  @override
  State<StagingStatus> createState() => _StagingStatusState();
}

class _StagingStatusState extends State<StagingStatus> {
  final _origin = BuildEnvironment.origin;
  http.Client? _client;
  String _status = 'Backend disconnected';
  bool _checking = false;
  bool _ready = false;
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
    try { ready = await StageApi(origin: _origin, client: client).health(); }
    catch (_) { /* No alternate backend or production fallback. */ }
    finally { client.close(); _client = null; }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _ready = ready;
      _status = ready ? 'Staging database ready' : 'Isolated backend unavailable';
    });
  }
  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: const Color(0xff101a20),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10, runSpacing: 2,
      children: [
        const Text('DEVELOPMENT / PHASE 03', style: TextStyle(color: TacetTokens.accentMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
        Semantics(liveRegion: true, child: Text(_status, style: TextStyle(fontSize: 12, color: _ready ? TacetTokens.success : TacetTokens.muted))),
        if (_origin != null)
          TextButton(onPressed: _checking ? null : _check, style: TextButton.styleFrom(minimumSize: const Size(44, 40)), child: const Text('Retry connection')),
      ],
    ),
  );
}
