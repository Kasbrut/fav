import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/widgets/app_group.dart';
import 'package:fav/features/install/application/install_form_controller.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the selected options both for first installs and registered servers.
class InstallOptionsTile extends ConsumerWidget {
  /// Creates the advanced installation settings row.
  const InstallOptionsTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(installFormProvider);
    return AppGroup(
      children: [
        ListTile(
          leading: const Icon(Icons.tune),
          title: Text(AppLocalizations.of(context)!.actionAdvanced),
          subtitle: Text(
            '${options.interfaceName} · UDP ${options.wgPort} '
            '· ${options.vpnSubnet}',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(advancedFormRoute),
        ),
      ],
    );
  }
}
