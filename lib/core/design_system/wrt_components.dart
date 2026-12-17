import 'package:material_ui/material_ui.dart';

import '../theme/design_tokens.dart';

class WrtCard extends StatelessWidget {
  const WrtCard({
    required this.child,
    this.padding = const EdgeInsets.all(DesignTokens.cardSpacing),
    this.backgroundColor,
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) => Card(
    color: backgroundColor,
    child: Padding(padding: padding, child: child),
  );
}

class WrtSectionHeader extends StatelessWidget {
  const WrtSectionHeader({
    required this.title, this.trailing, this.subtitle, super.key,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle!, style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant)),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class WrtStatusPill extends StatelessWidget {
  const WrtStatusPill({
    required this.label, this.icon = Icons.check_circle,
    this.color, super.key,
  });
  final String label;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(DesignTokens.radiusPill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(
            color: tint, fontSize: 12, fontWeight: FontWeight.w700,
          )),
        ]),
      ),
    );
  }
}

class WrtMetricCard extends StatelessWidget {
  const WrtMetricCard({
    required this.label, required this.value, required this.icon,
    this.detail, this.accent, super.key,
  });
  final String label;
  final String value;
  final IconData icon;
  final String? detail;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = accent ?? colors.primary;
    return WrtCard(
      padding: const EdgeInsets.all(DesignTokens.cardSpacing - 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: tint),
          const SizedBox(height: 14),
          Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 21, fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            )),
          const SizedBox(height: 3),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          if (detail != null) ...[
            const SizedBox(height: 5),
            Text(detail!, style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant, fontSize: 11)),
          ],
        ],
      ),
    );
  }
}

class WrtMonoText extends StatelessWidget {
  const WrtMonoText(this.value, {
    this.color, this.fontSize = 12, super.key,
  });
  final String value;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Text(value, style: TextStyle(
    fontFamily: 'monospace',
    fontSize: fontSize,
    color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
    fontFeatures: const [FontFeature.tabularFigures()],
  ));
}