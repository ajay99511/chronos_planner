import 'package:flutter/foundation.dart';

/// What the receipt engine needs to know about one retailer, as data.
///
/// ## How the parser is split
/// `receipt_parser.dart` is one engine that understands the *shapes* every
/// receipt shares: a name followed by its price on the same line (a till
/// slip, an invoice) or on a line of its own below it (an order email, an
/// order page), details such as "Sold by" in between, a printed delivery date
/// heading a group of items, and a printed last day to return. Those rules
/// apply to every retailer, including ones with no template.
///
/// A template only adds what is specific to one retailer: how to recognise
/// its receipts, its order-number format, and the boilerplate it prints that
/// would otherwise be mistaken for an item name ("Buy it again").
///
/// ## Adding a retailer
/// 1. Add a [RetailerTemplate] to [retailerTemplates] whose [store] matches a
///    `StorePreset` name if there is one, so its typical window is offered.
/// 2. Add a test to `test/features/purchases/receipts/receipt_parser_test.dart` with the
///    retailer's text as it really arrives: an email pasted, or OCR rows.
/// 3. Only if a layout cannot be expressed with these fields, teach the
///    engine the new shape: it then works for every retailer that uses it.
@immutable
class RetailerTemplate {
  const RetailerTemplate({
    required this.store,
    required this.identifiers,
    this.hints = const [],
    this.orderNumber,
    this.noise = const [],
    this.details = const [],
  });

  /// The retailer's name, as shown to the user and as its preset is named.
  final String store;

  /// Patterns that alone name this retailer: its name, its domain, an order
  /// number format nobody else uses. Each must be distinctive enough not to
  /// fire in ordinary prose — "target" is in plenty of sentences,
  /// "target.com" is not.
  final List<RegExp> identifiers;

  /// Phrases from this retailer's layout that are suggestive but not proof
  /// on their own ("Sold by:", "Item(s) Subtotal"). Two of them together
  /// identify the retailer when its name never appears, as on an order page
  /// screenshot cropped below the logo.
  final List<RegExp> hints;

  /// The retailer's order number, as group 1. Without one, the engine looks
  /// for a labelled "Order #" instead.
  final RegExp? orderNumber;

  /// Lines this retailer prints that are never part of an item: buttons,
  /// links and notices on an order page or email.
  final List<RegExp> noise;

  /// Lines this retailer prints between an item's name and its price that
  /// describe the item but are not its name.
  final List<RegExp> details;

  /// A recognition score for [text], or 0 when this is not the retailer.
  ///
  /// An identifier is worth [identifierWeight] and each distinct hint 1, and
  /// anything under [minScore] is 0: one hint alone is a coincidence.
  int score(String text) {
    var score = 0;
    for (final pattern in identifiers) {
      if (pattern.hasMatch(text)) score += identifierWeight;
    }
    for (final pattern in hints) {
      if (pattern.hasMatch(text)) score++;
    }
    return score >= minScore ? score : 0;
  }

  /// Where in [text] this retailer is first mentioned, for breaking a tie.
  int firstMention(String text) {
    var first = text.length;
    for (final pattern in [...identifiers, ...hints]) {
      final match = pattern.firstMatch(text);
      if (match != null && match.start < first) first = match.start;
    }
    return first;
  }

  static const int identifierWeight = 3;
  static const int minScore = 2;
}

RegExp _i(String pattern) =>
    RegExp(pattern, caseSensitive: false, multiLine: true);

/// Every retailer the parser recognises by name.
///
/// Order does not matter for recognition — the highest score wins, then the
/// earliest mention — but keep it alphabetical so it reads as a registry.
final List<RetailerTemplate> retailerTemplates = [
  RetailerTemplate(
    store: 'Amazon',
    identifiers: [
      _i(r'amazon\.(?:com|ca|co\.uk)'),
      _i(r'\bamazon\b'),
      // Amazon's order number, 3-7-7 digits, is unique to it.
      RegExp(r'\b\d{3}-\d{7}-\d{7}\b'),
    ],
    hints: [
      _i(r'^sold by\b'),
      _i(r'return or replace items?'),
      _i(r'item\(s\) subtotal'),
      _i(r'eligible through'),
      _i(r'buy it again'),
      _i(r'prime visa'),
    ],
    orderNumber: RegExp(r'\b(\d{3}-\d{7}-\d{7})\b'),
    noise: [
      _i(
        r'^(?:buy it again|view your item|track package|view order details|'
        r'share gift receipt|write a product review|leave seller feedback|'
        r'leave delivery feedback|get product support|ask product question|'
        r'archive order|view invoice|view related transactions|'
        r'problem with order|get help|return items?|replace items?|'
        r'see terms and conditions|conditions)\b',
      ),
    ],
  ),
  RetailerTemplate(
    store: 'Apple',
    identifiers: [_i(r'apple\.com'), _i(r'\bapple store\b')],
  ),
  RetailerTemplate(
    store: 'Best Buy',
    identifiers: [_i(r'best ?buy')],
    hints: [_i(r'geek squad'), _i(r'my best buy')],
  ),
  RetailerTemplate(
    store: 'Costco',
    identifiers: [_i(r'costco')],
    hints: [_i(r'\bmember\s*#?\s*\d{6,}'), _i(r'\bwarehouse\b')],
  ),
  RetailerTemplate(
    store: 'Home Depot',
    identifiers: [_i(r'home ?depot')],
    hints: [_i(r'how doers get more done')],
  ),
  RetailerTemplate(
    store: "Lowe's",
    identifiers: [_i(r"\blowe'?s\b"), _i(r'lowes\.com')],
  ),
  RetailerTemplate(
    store: 'Target',
    identifiers: [
      _i(r'target\.com'),
      _i(r'^target$'),
      _i(r'expect more\. ?pay less'),
      _i(r'target circle'),
    ],
    hints: [_i(r'\bredcard\b'), _i(r'\bdpci\b')],
  ),
  RetailerTemplate(
    store: 'Walmart',
    identifiers: [
      _i(r'walmart'),
      _i(r'wal-mart'),
      _i(r'save money\. ?live better'),
    ],
    hints: [_i(r'#\s*items sold'), _i(r'\bTC#\s*\d')],
  ),
];

/// The retailer [text] comes from, or null when none is recognised.
RetailerTemplate? detectRetailer(String text) {
  RetailerTemplate? best;
  var bestScore = 0;
  var bestAt = text.length + 1;
  for (final template in retailerTemplates) {
    final score = template.score(text);
    if (score == 0) continue;
    // The retailer's own name is near the top of a receipt; a later mention
    // ("paid with an Amazon gift card") is more likely to be incidental.
    final at = template.firstMention(text);
    if (score > bestScore || (score == bestScore && at < bestAt)) {
      best = template;
      bestScore = score;
      bestAt = at;
    }
  }
  return best;
}
