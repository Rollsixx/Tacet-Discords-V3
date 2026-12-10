import 'package:flutter/material.dart';
import '../../core/data/app_data.dart';
import '../../core/data/data_controller.dart';
import '../../core/data/api_client.dart';
import '../../design/tacet_theme.dart';

class StagingStatus extends StatefulWidget {
  const StagingStatus({super.key});
  @override
  State<StagingStatus> createState() => _StagingStatusState();
}

class _StagingStatusState extends State<StagingStatus> {
  AppData? _data;
  final _controller = DataController<bool>();
  LoadState? _reportedState;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final data = AppDataScope.of(context);
    if (identical(_data,data)) return;
    _data = data;
    if (data != null) _check();
  }

  Future<void> _check() async {
    final data = _data;
    if (data == null) return;
    await _controller.load((cancel) async {
      final health = await data.public.health(cancel:cancel);
      if (!health.ready) throw const ApiException(ApiFailure.unavailable);
      // Temporary data-layer contract probe until the real Home page arrives.
      await data.public.home(cancel:cancel,refresh:true);
      return true;
    });
  }

  // Report only a terminal state that survives the actual widget frame.
  // No credentials, response contents, or user records are logged.
  void _reportFrame(LoadState state) {
    if (_data == null || _reportedState == state ||
        (state != LoadState.ready && state != LoadState.failed)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _controller.state != state || _reportedState == state) return;
      _reportedState = state;
      final outcome = state == LoadState.ready
        ? 'ready' : 'failed:${_controller.error?.kind.name ?? 'unknown'}';
      debugPrint('TACET_STAGING_FRAME:$outcome');
    });
  }

  @override
  void dispose() { _controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, child) {
      if (_controller.state == LoadState.loading) _reportedState = null;
      _reportFrame(_controller.state);
      final ready = _data != null && _controller.state == LoadState.ready;
      final checking = _controller.state == LoadState.loading;
      final status = _data == null ? 'Backend disconnected'
        : checking ? 'Checking isolated backend…'
        : ready ? 'Staging database ready'
        : 'Isolated backend unavailable';
      return Container(
        width: double.infinity,
        color: const Color(0xff101a20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10, runSpacing: 2,
          children: [
            const Text('DEVELOPMENT / PHASE 09.1', style: TextStyle(color: TacetTokens.accentMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
            Semantics(
              container: true, identifier: 'staging-status', label: status,
              excludeSemantics: true, liveRegion: true,
              child: Text(status, style: TextStyle(fontSize: 12, color: ready ? TacetTokens.success : TacetTokens.muted)),
            ),
            if (_data != null)
              TextButton(onPressed: checking ? null : _check, style: TextButton.styleFrom(minimumSize: const Size(44, 40)), child: const Text('Retry connection')),
          ],
        ),
      );
    },
  );
}
