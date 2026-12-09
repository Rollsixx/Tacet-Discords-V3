import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/destinations.dart';
import '../../design/components.dart';
import '../../design/tacet_theme.dart';
import 'tacet_shell.dart';

class HomeShellPage extends StatefulWidget {
  const HomeShellPage({super.key});
  @override
  State<HomeShellPage> createState() => _HomeShellPageState();
}

class _HomeShellPageState extends State<HomeShellPage> {
  final _search = TextEditingController();
  @override
  void dispose() { _search.dispose(); super.dispose(); }
  void _submitSearch() {
    final query = _search.text.trim();
    if (query.isNotEmpty) context.go(Uri(path: '/profiles', queryParameters: {'search': query}).toString());
  }

  @override
  Widget build(BuildContext context) => TacetPageFrame(child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TacetPanel(child: LayoutBuilder(builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        final copy = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const TacetEyebrow('Wuthering Waves · Community build rankings'),
          const SizedBox(height: 12),
          Semantics(header: true, child: Text.rich(
            const TextSpan(text: 'See where your\n', children: [
              TextSpan(text: 'build stands.', style: TextStyle(color: TacetTokens.accentBright)),
            ]),
            style: Theme.of(context).textTheme.displaySmall?.copyWith(fontSize: wide ? 56 : 38),
          )),
          const SizedBox(height: 10),
          const Text('Share your Echo build. Find your place in the rankings.', style: TextStyle(color: TacetTokens.muted, fontSize: 15)),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: () => context.go('/import'), icon: const Icon(Icons.file_upload_outlined), label: const Text('Import Build')),
          const SizedBox(height: 18),
          const Text('Looking for someone?', style: TextStyle(color: TacetTokens.muted, fontSize: 13)),
          const SizedBox(height: 6),
          ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: TextField(
            key: const ValueKey('home-search'),
            controller: _search, maxLength: 64, textInputAction: TextInputAction.search,
            onSubmitted: (_) => _submitSearch(),
            decoration: InputDecoration(
              counterText: '', hintText: 'Search by player name or UID',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(onPressed: _submitSearch, tooltip: 'Search players', icon: const Icon(Icons.arrow_forward)),
            ),
          )),
        ]);
        const artwork = _ArtworkPreview();
        return wide ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(flex: 3, child: copy), const SizedBox(width: 24), const Expanded(flex: 2, child: artwork),
        ]) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          copy, const SizedBox(height: 24), artwork,
        ]);
      })),
      const SizedBox(height: 24),
      const TacetPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TacetEyebrow('Your next step'),
        SizedBox(height: 8),
        Text('From screenshot to leaderboard.', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        SizedBox(height: 16),
        _Journey(),
      ])),
      const SizedBox(height: 32),
      const TacetHeading(eyebrow: 'The featured contenders', title: 'Featured Resonators', description: 'Live featured rankings and rotation data will be connected in Phase 05.'),
      const SizedBox(height: 16),
      const TacetState(kind: TacetStateKind.planned, title: 'Rankings are not loaded in this shell', message: 'No player records, scores or featured rotation data are simulated.'),
      const SizedBox(height: 12),
      Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(onPressed: () => context.go('/leaderboards'), icon: const Icon(Icons.arrow_forward), label: const Text('All leaderboards'))),
    ],
  ));
}

class _ArtworkPreview extends StatelessWidget {
  const _ArtworkPreview();
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    constraints: const BoxConstraints(minHeight: 200),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [Color(0xff172730), Color(0xff101820)]),
      border: Border.all(color: const Color(0xff29414b)),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.start, children: [
        const TacetEyebrow('Artwork preview'),
        Align(alignment: Alignment.center, child: Image.asset('assets/artwork/Hiyuki.png', height: 144, fit: BoxFit.contain, semanticLabel: 'Hiyuki portrait from the original website')),
        const Text('Original Resonator artwork', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5),
        const Text('Design preview only · not a live featured selection', style: TextStyle(color: TacetTokens.muted, fontSize: 12)),
      ],
    )),
  );
}

class _Journey extends StatelessWidget {
  const _Journey();
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    const cards = [
      _Step('01', 'Import your screenshot', 'Scan your character and five Echoes automatically.'),
      _Step('02', 'Moderator review', 'Your build becomes public after approval.'),
      _Step('03', 'Enter the rankings', 'Identity-verified, eligible builds receive a score.'),
    ];
    if (constraints.maxWidth < 680) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 12), child: card),
    ]);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final card in cards) Expanded(child: Padding(padding: const EdgeInsets.only(right: 12), child: card)),
    ]);
  });
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.title, this.description);
  final String number, title, description;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
    TacetTag(number),
    const SizedBox(width: 10),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: 4),
      Text(description, style: Theme.of(context).textTheme.bodySmall),
    ])),
  ]);
}

class PlannedShellPage extends StatelessWidget {
  const PlannedShellPage({super.key, required this.content, required this.uri});
  final RouteContent content;
  final Uri uri;
  @override
  Widget build(BuildContext context) => TacetPageFrame(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      TacetHeading(eyebrow: content.eyebrow, title: content.title, description: content.description),
      const SizedBox(height: 20),
      if (uri.path == '/profiles' && (uri.queryParameters['search'] ?? '').isNotEmpty) ...[
        Text('Search context: ${uri.queryParameters['search']}', key: const ValueKey('search-context')),
        const SizedBox(height: 12),
      ],
      TacetTag('Implementation planned · Phase ${content.phase}'),
      const SizedBox(height: 12),
      const TacetState(kind: TacetStateKind.planned, title: 'Application shell ready', message: 'This page is registered and responsive. Its real data and actions will be implemented in the corresponding phase.'),
      const SizedBox(height: 16),
      OutlinedButton(onPressed: () => context.go('/'), child: const Text('Back to Home')),
    ],
  ));
}

class OverlayShellPage extends StatelessWidget {
  const OverlayShellPage({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
    body: SafeArea(child: Center(child: Padding(
      padding: EdgeInsets.all(24),
      child: TacetState(kind: TacetStateKind.planned, title: 'Tournament overlay', message: 'Standalone overlay route. Tournament integration is planned for Phase 13.'),
    ))),
  );
}

class NotFoundShellPage extends StatelessWidget {
  const NotFoundShellPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 640),
    child: Padding(padding: const EdgeInsets.all(24), child: Column(
      mainAxisSize: MainAxisSize.min, children: [
        const TacetState(kind: TacetStateKind.empty, title: 'Page not found', message: 'The requested Tacet Discords route does not exist.'),
        const SizedBox(height: 16),
        FilledButton(onPressed: () => context.go('/'), child: const Text('Back to Home')),
      ],
    )),
  ))));
}
