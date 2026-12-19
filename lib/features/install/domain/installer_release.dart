/// Release IDs verified by the project's provisioning tests.
/// Keep existing server management independent of fresh install eligibility.
const Map<String, Set<String>> installerReleases = {
  'debian': {'12', '13'},
  'ubuntu': {'24.04', '26.04'},
};

/// Match VERSION_ID exactly. A missing version cannot select a variant.
bool supportsInstallation(String id, String version) =>
    installerReleases[id]?.contains(version) ?? false;

/// Exact ID and VERSION_ID of the host for which scripts are selected.
typedef InstallerTarget = ({String id, String version});
