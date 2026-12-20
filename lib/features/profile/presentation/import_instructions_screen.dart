import 'package:fav/core/router/app_router.dart';
import 'package:fav/core/theme/app_dimens.dart';
import 'package:fav/core/widgets/app_page_body.dart';
import 'package:fav/core/widgets/primary_button.dart';
import 'package:fav/core/widgets/section_header.dart';
import 'package:fav/features/profile/presentation/widgets/instruction_step_card.dart';
import 'package:fav/features/profile/presentation/widgets/instruction_store_links.dart';
import 'package:fav/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Step-by-step instructions for importing the generated client profile into
/// the official WireGuard app.
///
/// The destination platform is selected explicitly because it need not match
/// the device on which FAV is running.
class ImportInstructionsScreen extends StatefulWidget {
  /// Creates an [ImportInstructionsScreen] for the server [serverId]. The id
  /// is only used to keep the back button consistent if the back stack has
  /// been cleared.
  const ImportInstructionsScreen({required this.serverId, super.key});

  /// Identifier of the server whose profile triggered this screen.
  final String serverId;

  @override
  State<ImportInstructionsScreen> createState() =>
      _ImportInstructionsScreenState();
}

class _ImportInstructionsScreenState extends State<ImportInstructionsScreen> {
  late _ClientPlatform _platform;
  bool _scan = false;

  @override
  void initState() {
    super.initState();
    _platform = switch (defaultTargetPlatform) {
      TargetPlatform.android => _ClientPlatform.android,
      TargetPlatform.iOS => _ClientPlatform.ios,
      TargetPlatform.macOS => _ClientPlatform.macos,
      TargetPlatform.windows => _ClientPlatform.windows,
      TargetPlatform.linux => _ClientPlatform.linux,
      TargetPlatform.fuchsia => _ClientPlatform.android,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final mobile =
        _platform == _ClientPlatform.android ||
        _platform == _ClientPlatform.ios;
    final steps = mobile && _scan
        ? _qrSteps(l10n, _platform)
        : _stepsFor(_platform, l10n);
    return Scaffold(
      appBar: AppBar(
        // Mirror ProfileResultScreen: pop when possible, fall back to the
        // profile screen so the user always has a visible way out.
        leading: IconButton(
          icon: const BackButtonIcon(),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(profileResultPath(widget.serverId));
            }
          },
        ),
        title: Text(l10n.instructionsTitle),
      ),
      body: AppPageBody(
        action: PrimaryButton(
          key: const Key('declare-profile-imported'),
          onPressed: () => context.pop(true),
          icon: Icons.check,
          label: l10n.instructionsDeclareImported,
        ),
        children: [
          SectionHeader(
            label: l10n.instructionsClientPlatformLabel,
            hint: l10n.instructionsClientPlatformHint,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            key: const Key('client-platform-selector'),
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final platform in _ClientPlatform.values)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(platform.label),
                  selected: platform == _platform,
                  onSelected: (_) => setState(() => _platform = platform),
                ),
            ],
          ),
          if (mobile) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.description_outlined),
                  showCheckmark: false,
                  label: Text(
                    _platform == _ClientPlatform.android
                        ? l10n.instructionsTabThisPhoneAndroid
                        : l10n.instructionsTabThisPhoneIos,
                  ),
                  selected: !_scan,
                  onSelected: (_) => setState(() => _scan = false),
                ),
                ChoiceChip(
                  avatar: const Icon(Icons.qr_code),
                  showCheckmark: false,
                  label: Text(l10n.instructionsTabOtherPhone),
                  selected: _scan,
                  onSelected: (_) => setState(() => _scan = true),
                ),
              ],
            ),
          ],
          for (final step in steps) ...[
            if (step != steps.first) const Divider(height: 1),
            InstructionStepCard(
              number: step.number,
              title: step.title,
              description: step.description,
              screenshotAsset: step.screenshotAsset,
              storeLinks: step.storeLinks,
            ),
          ],
        ],
      ),
    );
  }
}

/// Supported destinations for the minimal client instructions.
enum _ClientPlatform { android, ios, macos, windows, linux }

extension on _ClientPlatform {
  String get label => switch (this) {
    _ClientPlatform.android => 'Android',
    _ClientPlatform.ios => 'iOS / iPadOS',
    _ClientPlatform.macos => 'macOS',
    _ClientPlatform.windows => 'Windows',
    _ClientPlatform.linux => 'Linux',
  };
}

/// Lightweight value object for an instruction step.
///
/// Kept private — instruction content is static UI and does not need to leak
/// outside this screen. The visual screenshot slot lives on
/// [InstructionStepCard.screenshotAsset]; when artwork is shipped, pass it
/// inline in the builder below. The "install" steps instead carry [storeLinks]
/// and render store buttons rather than a screenshot.
class _InstructionStep {
  const _InstructionStep({
    required this.number,
    required this.title,
    required this.description,
    this.screenshotAsset,
    this.storeLinks = const [],
  });

  final int number;
  final String title;
  final String description;
  final String? screenshotAsset;
  final List<WireguardStore> storeLinks;
}

List<_InstructionStep> _androidSteps(AppLocalizations l10n) => [
  _InstructionStep(
    number: 1,
    title: l10n.instructionsAndroidStep1Title,
    description: l10n.instructionsAndroidStep1Body,
    storeLinks: const [WireguardStore.playStore],
  ),
  _InstructionStep(
    number: 2,
    title: l10n.instructionsAndroidStep2Title,
    description: l10n.instructionsAndroidStep2Body,
  ),
  _InstructionStep(
    number: 3,
    title: l10n.instructionsAndroidStep3Title,
    description: l10n.instructionsAndroidStep3Body,
  ),
  _InstructionStep(
    number: 4,
    title: l10n.instructionsAndroidStep4Title,
    description: l10n.instructionsAndroidStep4Body,
    screenshotAsset: 'lib/assets/help/import/wireguard-android-import.webp',
  ),
  _InstructionStep(
    number: 5,
    title: l10n.instructionsAndroidStep5Title,
    description: l10n.instructionsAndroidStep5Body,
  ),
  _InstructionStep(
    number: 6,
    title: l10n.instructionsAndroidStep6Title,
    description: l10n.instructionsAndroidStep6Body,
  ),
  _InstructionStep(
    number: 7,
    title: l10n.instructionsAndroidProtectionTitle,
    description: l10n.instructionsAndroidProtectionBody,
  ),
];

List<_InstructionStep> _iosSteps(AppLocalizations l10n) => [
  _InstructionStep(
    number: 1,
    title: l10n.instructionsIosStep1Title,
    description: l10n.instructionsIosStep1Body,
    storeLinks: const [WireguardStore.appStore],
  ),
  _InstructionStep(
    number: 2,
    title: l10n.instructionsIosStep2Title,
    description: l10n.instructionsIosStep2Body,
  ),
  _InstructionStep(
    number: 3,
    title: l10n.instructionsIosStep3Title,
    description: l10n.instructionsIosStep3Body,
    screenshotAsset: 'lib/assets/help/import/wireguard-ios-import.webp',
  ),
  _InstructionStep(
    number: 4,
    title: l10n.instructionsIosStep4Title,
    description: l10n.instructionsIosStep4Body,
  ),
  _InstructionStep(
    number: 5,
    title: l10n.instructionsIosStep5Title,
    description: l10n.instructionsIosStep5Body,
  ),
  _InstructionStep(
    number: 6,
    title: l10n.instructionsExternalMeasureTitle,
    description: l10n.instructionsExternalMeasureBody('iOS / iPadOS'),
  ),
];

List<_InstructionStep> _desktopSteps(
  AppLocalizations l10n,
  _ClientPlatform platform,
) => [
  _InstructionStep(
    number: 1,
    title: l10n.instructionsDesktopStep1Title(platform.label),
    description: l10n.instructionsDesktopStep1Body,
  ),
  _InstructionStep(
    number: 2,
    title: l10n.instructionsDesktopStep2Title,
    description: l10n.instructionsDesktopStep2Body,
  ),
  _InstructionStep(
    number: 3,
    title: l10n.instructionsExternalMeasureTitle,
    description: l10n.instructionsExternalMeasureBody(platform.label),
  ),
];

List<_InstructionStep> _stepsFor(
  _ClientPlatform platform,
  AppLocalizations l10n,
) => switch (platform) {
  _ClientPlatform.android => _androidSteps(l10n),
  _ClientPlatform.ios => _iosSteps(l10n),
  _ClientPlatform.macos ||
  _ClientPlatform.windows ||
  _ClientPlatform.linux => _desktopSteps(l10n, platform),
};

List<_InstructionStep> _qrSteps(
  AppLocalizations l10n,
  _ClientPlatform platform,
) => [
  _InstructionStep(
    number: 1,
    title: l10n.instructionsQrStep1Title,
    description: l10n.instructionsQrStep1Body,
    storeLinks: [
      if (platform == _ClientPlatform.android)
        WireguardStore.playStore
      else
        WireguardStore.appStore,
    ],
  ),
  _InstructionStep(
    number: 2,
    title: l10n.instructionsQrStep2Title,
    description: l10n.instructionsQrStep2Body,
  ),
  _InstructionStep(
    number: 3,
    title: l10n.instructionsQrStep3Title,
    description: l10n.instructionsQrStep3Body,
  ),
  _InstructionStep(
    number: 4,
    title: l10n.instructionsQrStep4Title,
    description: l10n.instructionsQrStep4Body,
  ),
  _InstructionStep(
    number: 5,
    title: l10n.instructionsQrStep5Title,
    description: l10n.instructionsQrStep5Body,
  ),
  _InstructionStep(
    number: 6,
    title: l10n.instructionsQrStep6Title,
    description: l10n.instructionsQrStep6Body,
  ),
  _InstructionStep(
    number: 7,
    title: platform == _ClientPlatform.android
        ? l10n.instructionsAndroidProtectionTitle
        : l10n.instructionsExternalMeasureTitle,
    description: platform == _ClientPlatform.android
        ? l10n.instructionsAndroidProtectionBody
        : l10n.instructionsExternalMeasureBody(platform.label),
  ),
];
