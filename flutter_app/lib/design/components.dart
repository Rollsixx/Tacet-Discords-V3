import 'package:flutter/material.dart';
import 'tacet_theme.dart';

class TacetPanel extends StatelessWidget {
  const TacetPanel({super.key, required this.child, this.padding = const EdgeInsets.all(24)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      gradient: TacetTokens.panelGradient,
      borderRadius: BorderRadius.circular(TacetTokens.panelRadius),
      border: Border.all(color: TacetTokens.border),
    ),
    child: child,
  );
}

class TacetEyebrow extends StatelessWidget {
  const TacetEyebrow(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: Theme.of(context).textTheme.labelMedium?.copyWith(color: TacetTokens.accent, letterSpacing: 2),
  );
}

class TacetHeading extends StatelessWidget {
  const TacetHeading({super.key, required this.eyebrow, required this.title, required this.description});
  final String eyebrow;
  final String title;
  final String description;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TacetEyebrow(eyebrow),
      const SizedBox(height: 12),
      Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.headlineMedium)),
      const SizedBox(height: 8),
      ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620), child: Text(description, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: TacetTokens.muted))),
    ],
  );
}

class TacetTag extends StatelessWidget {
  const TacetTag(this.label, {super.key, this.color = TacetTokens.accent});
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      border: Border.all(color: color.withValues(alpha: .35)),
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color)),
  );
}

enum TacetStateKind { loading, empty, error, planned }

class TacetState extends StatelessWidget {
  const TacetState({super.key, required this.kind, required this.title, required this.message, this.onRetry});
  final TacetStateKind kind;
  final String title;
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    final icon = switch (kind) {
      TacetStateKind.loading => Icons.hourglass_top,
      TacetStateKind.empty => Icons.inbox_outlined,
      TacetStateKind.error => Icons.error_outline,
      TacetStateKind.planned => Icons.construction_outlined,
    };
    final color = kind == TacetStateKind.error ? TacetTokens.error : TacetTokens.accentMuted;
    return TacetPanel(child: Semantics(
      liveRegion: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: color, size: 28),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        Text(message, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: TacetTokens.muted)),
        if (kind == TacetStateKind.loading) ...[
          const SizedBox(height: 16),
          const LinearProgressIndicator(semanticsLabel: 'Loading'),
        ],
        if (kind == TacetStateKind.error && onRetry != null) ...[
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ]),
    ));
  }
}
