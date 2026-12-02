/// A retailer's typical return window, offered as a starting value.
///
/// **Not authoritative, and never treated as such.** Windows depend on the
/// retailer, the product category and the membership tier, and they change.
/// A preset only fills in the form; the sheet labels them "typical — check
/// your receipt", and the user can edit the number before saving.
class StorePreset {
  const StorePreset({
    required this.store,
    required this.returnWindowDays,
    required this.caveat,
  });

  final String store;
  final int returnWindowDays;

  /// The exception most likely to catch someone out, in a few words.
  final String caveat;
}

/// Typical US policies as of 2025. US-only because the app ships one locale;
/// a second market needs its own list, not a translation of this one.
const List<StorePreset> usStorePresets = [
  StorePreset(
    store: 'Amazon',
    returnWindowDays: 30,
    caveat: 'Counts from delivery',
  ),
  StorePreset(
    store: 'Walmart',
    returnWindowDays: 90,
    caveat: 'Electronics 30 days',
  ),
  StorePreset(
    store: 'Target',
    returnWindowDays: 90,
    caveat: 'Electronics 30 days',
  ),
  StorePreset(
    store: 'Best Buy',
    returnWindowDays: 15,
    caveat: 'Longer for members',
  ),
  StorePreset(
    store: 'Costco',
    returnWindowDays: 90,
    caveat: 'Electronics and appliances; most else has no limit',
  ),
  StorePreset(
    store: 'Apple',
    returnWindowDays: 14,
    caveat: 'Counts from delivery',
  ),
  StorePreset(
    store: 'Home Depot',
    returnWindowDays: 90,
    caveat: 'Some items 30 days',
  ),
  StorePreset(
    store: "Lowe's",
    returnWindowDays: 90,
    caveat: 'Some items 30 days',
  ),
];

/// The preset for [store], matched case-insensitively, or null.
StorePreset? storePresetFor(String store) {
  final key = store.trim().toLowerCase();
  for (final preset in usStorePresets) {
    if (preset.store.toLowerCase() == key) return preset;
  }
  return null;
}
