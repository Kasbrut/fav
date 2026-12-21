import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/utils/relative_time.dart';
import 'package:fav/core/widgets/app_feature_header.dart';
import 'package:fav/core/widgets/app_illustrated_content.dart';
import 'package:fav/core/widgets/monospace_text.dart';
import 'package:fav/features/servers/domain/server.dart';
import 'package:fav/features/servers/presentation/widgets/server_illustration.dart';
import 'package:fav/features/servers/presentation/widgets/server_state_indicator.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The same identity and saved configuration in the list and the detail.
/// Live monitoring belongs only to the detail and never starts from a list.
class ServerIdentity extends StatelessWidget {
  /// Combines the stored server identity and configuration.
  const ServerIdentity({
    required this.server,
    this.detailed = false,
    super.key,
  });

  /// Stored server, including its most recent successful contact.
  final Server server;

  /// Allow selecting the full address on the detail page.
  final bool detailed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = AppLocalizations.of(context)!;
    const secondary = AppHeroSurface.muted;
    final host = server.host.contains(':') && !server.host.startsWith('[')
        ? '[${server.host}]'
        : server.host;
    final lastSeen = server.lastSeenAt;
    final metadata = server.metadata;
    final osName = switch (metadata?.osId) {
      'debian' => 'Debian',
      'ubuntu' => 'Ubuntu',
      final name => name,
    };
    final identity = AppIllustratedContent(
      illustration: const ServerIllustration(),
      preferredTextWidth: 240,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        server.label,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontSize: detailed ? 27 : 23,
                          color: AppHeroSurface.foreground,
                        ),
                        maxLines: detailed ? null : 2,
                        overflow: detailed ? null : TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    MonospaceText(
                      '${server.username}@$host:${server.sshPort}',
                      selectable: detailed,
                      style: const TextStyle(
                        color: secondary,
                        fontSize: 13,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ServerStateIndicator(server: server, foreground: secondary),
              if (metadata != null)
                Text(
                  '$osName ${metadata.osVersion}',
                  style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            lastSeen == null
                ? t.lastSeenNever
                : '${t.metaLastSeen} · ${relativeTime(t, lastSeen)}',
            style: theme.textTheme.bodySmall?.copyWith(color: secondary),
          ),
        ],
      ),
    );
    // On Android the selectable address can otherwise mask the other
    // labels. Keep the compact list entry as a single tap target.
    if (!detailed) return identity;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: identity,
    );
  }
}
