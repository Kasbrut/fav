import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/features/profile/presentation/widgets/instruction_store_links.dart';
import 'package:material_ui/material_ui.dart';

/// A single numbered step in the import-instructions flow.
///
/// Renders a numeric badge, a short title, a description, and an optional
/// supporting action or screenshot.
class InstructionStepCard extends StatelessWidget {
  /// Creates an [InstructionStepCard].
  const InstructionStepCard({
    required this.number,
    required this.title,
    required this.description,
    this.screenshotAsset,
    this.storeLinks = const [],
    super.key,
  });

  /// 1-based ordinal shown in the badge.
  final int number;

  /// Short step title.
  final String title;

  /// Longer step description, one or two plain sentences.
  final String description;

  /// Optional asset path for a supporting screenshot.
  final String? screenshotAsset;

  /// Store links shown in place of a screenshot for the "install" steps. When
  /// non-empty these take precedence over [screenshotAsset] and the
  /// placeholder. Defaults to an empty list.
  final List<WireguardStore> storeLinks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StepBadge(number: number),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      description,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (storeLinks.isNotEmpty || screenshotAsset != null)
            const SizedBox(height: AppSpacing.md),
          if (storeLinks.isNotEmpty)
            InstructionStoreLinks(stores: storeLinks)
          else if (screenshotAsset != null)
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  child: Image.asset(
                    screenshotAsset!,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StepBadge extends StatelessWidget {
  const _StepBadge({required this.number});

  final int number;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 28, minWidth: 28),
      padding: const EdgeInsets.all(AppSpacing.xs),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$number',
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onPrimaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
