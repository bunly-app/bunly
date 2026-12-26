import 'package:flutter/material.dart';

class BunlyLogoMark extends StatelessWidget {
  const BunlyLogoMark({
    super.key,
    this.size = 36,
    this.borderRadius = 10,
    this.withShadow = false,
  });

  final double size;
  final double borderRadius;
  final bool withShadow;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: withShadow
            ? [
                BoxShadow(
                  color: colors.primary.withValues(alpha: dark ? 0.24 : 0.16),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          'assets/images/bunly_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
          semanticLabel: 'Logo Bunly',
          errorBuilder: (_, _, _) => Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: colors.primaryContainer,
              borderRadius: BorderRadius.circular(borderRadius),
            ),
            child: Text(
              '文',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: dark ? colors.onPrimaryContainer : colors.onPrimary,
                fontSize: size * 0.5,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The same lockup appears at launch, on account screens and across the learning tabs.
class BunlyWordmark extends StatelessWidget {
  const BunlyWordmark({super.key});
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Bunly',
      header: true,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              'Bunly',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontSize: 27,
                letterSpacing: -1.2,
                height: 1.18,
                fontWeight: FontWeight.w900,
                color: colors.primary,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 19,
              color: Color(0xfff6b728),
            ),
          ),
        ],
      ),
    );
  }
}

class BunlyBrand extends StatelessWidget {
  const BunlyBrand({super.key, this.subtitle = 'Học ngữ pháp qua câu thật'});

  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const BunlyWordmark(),
        const SizedBox(height: 10),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
