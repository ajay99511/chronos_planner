/// Switches for features that exist in the code but are not on for users.
///
/// Compile-time constants, read with `--dart-define`, because there is no
/// backend to serve remote configuration yet. Replace with a remote source
/// when one exists; until then a flag cannot change after a build ships.
abstract final class FeatureFlags {
  /// Analysing receipts with a cloud model instead of on the device.
  ///
  /// **Off, and nothing reads it yet.** No cloud analyser exists: building
  /// one needs consent UI, a privacy policy, a backend and a key, and the
  /// owner decided that on-device analysis comes first (plan 0003, ADR
  /// 0023). The seam it will plug into is `ReceiptAnalyzer`. Turning this on
  /// without those pieces must not send anything anywhere.
  static const bool cloudReceiptAnalysis =
      bool.fromEnvironment('CLOUD_RECEIPT_ANALYSIS');
}
