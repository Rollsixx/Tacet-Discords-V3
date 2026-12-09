import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/destinations.dart';
import '../../design/tacet_theme.dart';
import 'staging_status.dart';

class TacetShell extends StatelessWidget {
  const TacetShell({super.key, required this.path, required this.child});
  final String path;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < TacetTokens.phone;
    final desktop = width >= TacetTokens.desktop;
    return Scaffold(
      body: SafeArea(
        bottom: !phone,
        child: Column(children: [
          _Header(path: path, phone: phone, desktop: desktop),
          const StagingStatus(),
          Expanded(child: child),
        ]),
      ),
      bottomNavigationBar: phone ? SafeArea(
        top: false, child: Container(
          key: const ValueKey('mobile-navigation'),
          decoration: const BoxDecoration(
            color: TacetTokens.deep,
            border: Border(top: BorderSide(color: TacetTokens.border)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Row(children: [
            for (final d in publicDestinations) Expanded(child: _NavItem(d: d, path: path, compact: true)),
          ]),
        ),
      ) : null,
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();
  @override
  Widget build(BuildContext context) => TextButton(
    key: const ValueKey('brand-home'),
    onPressed: () => context.go('/'),
    style: TextButton.styleFrom(padding: const EdgeInsets.all(4), foregroundColor: TacetTokens.text),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 36, height: 36, padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: const Color(0xff10232a), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xff2b6668))),
        child: Image.asset('assets/branding/tacet-logo.png', fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) => const Icon(Icons.graphic_eq, color: TacetTokens.accent)),
      ),
      const SizedBox(width: 10),
      const Flexible(
        child: Text.rich(
          TextSpan(
            text: 'TACET', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, letterSpacing: 1.1),
            children: [TextSpan(text: 'DISCORDS', style: TextStyle(color: TacetTokens.accent))],
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          semanticsLabel: 'Tacet Discords',
        ),
      ),
    ]),
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.path, required this.phone, required this.desktop});
  final String path;
  final bool phone;
  final bool desktop;
  @override
  Widget build(BuildContext context) {
    final nav = Container(
      key: const ValueKey('header-navigation'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xff0d151b), border: Border.all(color: const Color(0xff26343c)),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Wrap(alignment: WrapAlignment.center, spacing: 4, runSpacing: 4, children: [
        for (final d in publicDestinations) _NavItem(d: d, path: path),
      ]),
    );
    const version = Text('V3 / BETA', style: TextStyle(color: TacetTokens.accent, fontSize: 12, letterSpacing: 1.1));
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(color: TacetTokens.background, border: Border(bottom: BorderSide(color: TacetTokens.border))),
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: TacetTokens.contentMax),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: phone ? 12 : 24, vertical: 12),
          child: desktop ? Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const _Brand(), Flexible(child: nav), version,
          ]) : Column(children: [
            // The original site hides its version badge at widths <= 900px.
            // A constrained brand prevents narrow screens or wider fonts from
            // forcing the header row beyond its available width.
            if (phone)
              const Align(alignment: Alignment.centerLeft, child: _Brand())
            else
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Flexible(child: _Brand()),
                if (MediaQuery.sizeOf(context).width > 900) ...[
                  const SizedBox(width: 8),
                  const Flexible(child: version),
                ],
              ]),
            if (!phone) ...[const SizedBox(height: 8), nav],
          ]),
        ),
      )),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.d, required this.path, this.compact = false});
  final TacetDestination d;
  final String path;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final selected = d.path == path;
    final color = selected ? TacetTokens.accentBright : TacetTokens.muted;
    return Semantics(
      selected: selected,
      label: compact ? d.label : null,
      child: TextButton(
        key: ValueKey('nav-${d.path}'),
        onPressed: () => context.go(d.path),
        style: TextButton.styleFrom(
          foregroundColor: color,
          backgroundColor: selected ? TacetTokens.accentSoft : Colors.transparent,
          padding: EdgeInsets.symmetric(horizontal: compact ? 1 : 13, vertical: compact ? 7 : 10),
          minimumSize: Size(compact ? 0 : 44, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
        child: compact ? Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(d.icon, size: 21),
          const SizedBox(height: 4),
          Text(d.compactLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
        ]) : Text(d.label),
      ),
    );
  }
}

class TacetPageFrame extends StatelessWidget {
  const TacetPageFrame({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final narrow = constraints.maxWidth < TacetTokens.phone;
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(center: Alignment(.8, -1), radius: 1.3, colors: [Color(0xff142329), TacetTokens.background], stops: [0, .58]),
      ),
      child: Scrollbar(child: SingleChildScrollView(
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: TacetTokens.contentMax),
          child: Padding(
            padding: EdgeInsets.fromLTRB(narrow ? 16 : 28, narrow ? 24 : 40, narrow ? 16 : 28, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              child,
              const SizedBox(height: 48),
              const _Footer(),
            ]),
          ),
        )),
      )),
    );
  });
}

class _Footer extends StatelessWidget {
  const _Footer();
  Future<void> _discord(BuildContext context) async {
    try {
      if (await launchUrl(Uri.parse('https://discord.gg/DqxJjKdaWc'), mode: LaunchMode.externalApplication)) return;
    } catch (_) { /* External opening is user-initiated only. */ }
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open Discord.')));
  }
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const Divider(),
    const SizedBox(height: 16),
    const Text('TACET DISCORDS V3', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: 1)),
    const SizedBox(height: 6),
    const Text('Independent Wuthering Waves community project.', style: TextStyle(color: TacetTokens.muted, fontSize: 13)),
    const Text('Game artwork © KURO GAMES', style: TextStyle(color: TacetTokens.muted, fontSize: 12)),
    const SizedBox(height: 8),
    Wrap(spacing: 4, runSpacing: 4, children: [
      TextButton(onPressed: () => context.go('/changelog'), child: const Text('Changelog')),
      TextButton(onPressed: () => _discord(context), child: const Text('Discord')),
      TextButton(onPressed: () => context.go('/privacy'), child: const Text('Privacy')),
      TextButton(onPressed: () => context.go('/terms'), child: const Text('Terms')),
      TextButton(onPressed: () => context.go('/submission-status'), child: const Text('Check submission status')),
    ]),
    const Divider(),
    const Text('Fan-made community tools and rankings.', style: TextStyle(color: TacetTokens.muted, fontSize: 12)),
  ]);
}
