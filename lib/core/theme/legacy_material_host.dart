// Legacy descendants look up the SDK Material ancestor by type.
// ignore: deprecated_member_use, migrate_design_widgets
import 'package:flutter/material.dart' as legacy;
import 'package:material_ui/material_ui.dart';

/// Supplies Material context to widgets from dependencies that still use
/// Flutter's bundled Material library.
class LegacyMaterialHost extends StatelessWidget {
  /// Creates a host for a legacy widget subtree.
  const LegacyMaterialHost({required this.child, super.key});

  /// The dependency's widget subtree.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Bridge themes and localization for dependencies on SDK Material.
    // ignore: deprecated_member_use
    return MaterialUiCompatibilityBridge(
      child: legacy.Material(
        type: legacy.MaterialType.transparency,
        child: child,
      ),
    );
  }
}
