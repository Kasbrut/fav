import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/responsive_app_bar.dart';
import 'package:fav/features/help/presentation/help_index.dart';
import 'package:fav/features/help/presentation/widgets/help_search.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Search by code, symptom, cause or suggested fix.
class TroubleshootingListScreen extends StatelessWidget {
  /// Creates the error index.
  const TroubleshootingListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: ResponsiveAppBar(
        title: t.helpTroubleshootingTitle,
        maxContentWidth: AppSizes.contentMaxWidth,
      ),
      body: HelpSearch(entries: errorIndex(t)),
    );
  }
}
