import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:chronosky/core/result.dart';
import 'package:chronosky/design_system/app_theme.dart';
import 'package:chronosky/features/purchases/data/receipt_finding.dart';
import 'package:chronosky/features/purchases/data/receipt_finding_repository.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/data/store_presets.dart';
import 'package:chronosky/features/purchases/receipts/receipt_analyzer.dart'
    show ReceiptGap;
import 'package:chronosky/features/purchases/receipts/receipt_findings.dart';
import 'package:chronosky/features/purchases/state/purchase_provider.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:chronosky/features/purchases/ui/store_policy_sheet.dart';

/// The Stores view of the Receipts tab: what each store and seller allows,
/// where that came from, what its receipts usually leave out, and
/// suggestions from past imports to accept or dismiss (plan 0003, S6).
class StorePoliciesView extends StatefulWidget {
  const StorePoliciesView({super.key});

  @override
  State<StorePoliciesView> createState() => _StorePoliciesViewState();
}

class _StorePoliciesViewState extends State<StorePoliciesView> {
  StreamSubscription<List<ReceiptFinding>>? _findingsSub;
  StreamSubscription<List<SuggestionDismissal>>? _dismissalsSub;
  List<ReceiptFinding> _findings = const [];
  Set<SuggestionDismissal> _dismissed = const {};

  @override
  void initState() {
    super.initState();
    final repo = context.read<ReceiptFindingRepository>();
    _findingsSub = repo.watchAll().listen(
          (f) => setState(() => _findings = f),
          // Findings only add hints; without them the view still shows
          // every policy.
          onError: (Object _) {},
        );
    _dismissalsSub = repo.watchDismissals().listen(
          (d) => setState(() => _dismissed = d.toSet()),
          onError: (Object _) {},
        );
  }

  @override
  void dispose() {
    _findingsSub?.cancel();
    _dismissalsSub?.cancel();
    super.dispose();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _accept(PolicySuggestion s, PolicyBook book) async {
    final existing =
        book.confirmed.where((p) => p.matches(s.store, '')).firstOrNull;
    final result = await context.read<StorePolicyProvider>().save(
          StorePolicy(
            store: s.store,
            returnWindowDays: s.returnWindowDays ?? existing?.returnWindowDays,
            warranty: s.warranty ?? existing?.warranty,
          ),
        );
    if (!mounted) return;
    if (result is Failure) {
      _snack('Could not save the policy for ${s.store}. Please try again.');
    }
  }

  Future<void> _dismiss(PolicySuggestion s) async {
    final result =
        await context.read<ReceiptFindingRepository>().dismiss(s.dismissal);
    if (!mounted) return;
    if (result is Failure) _snack('Could not dismiss that. Please try again.');
  }

  @override
  Widget build(BuildContext context) {
    final book = context.watch<StorePolicyProvider>().book;
    final purchases = context.watch<PurchaseProvider>().purchases;
    final pad = AppResponsive.pagePadding(context);

    // Your stores: any you have receipts from or a policy for, each with
    // the sellers seen there.
    final names = <String, String>{};
    final sellers = <String, Map<String, String>>{};
    void addStore(String store, String seller) {
      final key = StorePolicy.key(store);
      if (key.isEmpty) return;
      names.putIfAbsent(key, () => store.trim());
      if (seller.trim().isNotEmpty) {
        sellers
            .putIfAbsent(key, () => {})
            .putIfAbsent(StorePolicy.key(seller), () => seller.trim());
      }
    }

    for (final p in book.confirmed) {
      addStore(p.store, p.seller);
    }
    for (final p in purchases) {
      if (!p.isDemo) addStore(p.store, p.seller);
    }
    final yours = names.keys.toList()
      ..sort((a, b) => names[a]!.compareTo(names[b]!));
    final others = [
      for (final preset in usStorePresets)
        if (!names.containsKey(StorePolicy.key(preset.store))) preset,
    ];
    final suggestions = suggestPolicies(_findings, book, _dismissed);

    return ListView(
      key: const Key('stores-list'),
      padding: EdgeInsets.fromLTRB(pad, 0, pad, AppSpacing.xxl),
      children: [
        for (final s in suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: _SuggestionCard(
              suggestion: s,
              onAccept: () => _accept(s, book),
              onDismiss: () => _dismiss(s),
            ),
          ),
        if (yours.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(
              'Stores appear here once you add receipts from them. You can '
              'set a policy for any store below.',
              key: const Key('stores-empty'),
              style:
                  AppTextStyles.body.copyWith(color: AppColors.textSecondary),
            ),
          )
        else ...[
          Semantics(
            header: true,
            child: Text('YOUR STORES', style: AppTextStyles.label),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final key in yours)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _StoreCard(
                key: ValueKey('store-$key'),
                store: names[key]!,
                sellers: (sellers[key]?.values.toList() ?? [])..sort(),
                book: book,
                gaps: usualGaps(names[key]!, _findings),
                onEdit: (seller) => StorePolicySheet.show(
                  context,
                  store: names[key]!,
                  seller: seller,
                  current: book.confirmed
                      .where((p) => p.matches(names[key]!, seller))
                      .firstOrNull,
                  typicalWindowDays: seller.isEmpty
                      ? storePresetFor(names[key]!)?.returnWindowDays
                      : book.returnWindow(names[key]!).value,
                ),
              ),
            ),
        ],
        if (others.isNotEmpty)
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: const Key('stores-others'),
              tilePadding: EdgeInsets.zero,
              title: Text(
                'Other stores (${others.length})',
                style: AppTextStyles.body,
              ),
              subtitle: Text(
                'Typical policies. Set your own before your first receipt.',
                style: AppTextStyles.bodySmall
                    .copyWith(color: AppColors.textSecondary),
              ),
              children: [
                for (final preset in others)
                  ListTile(
                    key: ValueKey('other-${preset.store}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(preset.store, style: AppTextStyles.body),
                    subtitle: Text(
                      '${preset.returnWindowDays} days, typical · '
                      '${preset.caveat}',
                      style: AppTextStyles.bodySmall
                          .copyWith(color: AppColors.textSecondary),
                    ),
                    trailing: IconButton(
                      tooltip: 'Set a policy for ${preset.store}',
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: AppColors.textSecondary,
                      ),
                      onPressed: () => StorePolicySheet.show(
                        context,
                        store: preset.store,
                        typicalWindowDays: preset.returnWindowDays,
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "You kept 30-day returns on 2 Walmart receipts", with Use and Dismiss.
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.onAccept,
    required this.onDismiss,
  });

  final PolicySuggestion suggestion;
  final VoidCallback onAccept;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final s = suggestion;
    final what = s.returnWindowDays != null
        ? '${s.returnWindowDays}-day returns'
        : 'a ${s.warranty!.label} warranty';
    final use = s.returnWindowDays != null
        ? 'Use ${s.returnWindowDays} days'
        : 'Use ${s.warranty!.label}';
    final fill = Color.alphaBlend(
      AppColors.neonCyan.withValues(alpha: 0.10),
      AppColors.surface,
    );
    return Container(
      key: ValueKey(
        'suggestion-${StorePolicy.key(s.store)}-${s.dismissal.field}',
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.neonCyan.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 20,
                color: AppColors.readable(AppColors.neonCyan, on: fill),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'You kept $what on ${s.count} ${s.store} receipts. Use '
                  'that for ${s.store} from now on?',
                  style: AppTextStyles.body,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              TextButton(
                key: const Key('suggestion-dismiss'),
                onPressed: onDismiss,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                  minimumSize: const Size(0, 48),
                ),
                child: const Text('Dismiss'),
              ),
              FilledButton(
                key: const Key('suggestion-accept'),
                onPressed: onAccept,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  minimumSize: const Size(0, 48),
                ),
                child: Text(use),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One store: its return window and warranty with their sources, what its
/// receipts usually leave out, and its sellers.
class _StoreCard extends StatelessWidget {
  const _StoreCard({
    super.key,
    required this.store,
    required this.sellers,
    required this.book,
    required this.gaps,
    required this.onEdit,
  });

  final String store;
  final List<String> sellers;
  final PolicyBook book;
  final Set<ReceiptGap> gaps;

  /// Edit, or reset, the store's policy (empty seller) or a seller's. The
  /// reset lives in the sheet: a button beside each line squeezed the text
  /// into a narrow column on a small phone at large text.
  final ValueChanged<String> onEdit;

  static String _window(Sourced<int> w) => switch (w.source) {
        ValueSource.yourPolicy => '${w.value} days · your policy',
        ValueSource.typical => '${w.value} days · typical, check your receipts',
        _ => 'not known',
      };

  static String _gap(ReceiptGap g) => switch (g) {
        ReceiptGap.store => 'store',
        ReceiptGap.date => 'date',
        ReceiptGap.orderNumber => 'order number',
        ReceiptGap.price => 'prices',
        ReceiptGap.returnInfo => 'return policy',
        ReceiptGap.warranty => 'warranty',
      };

  @override
  Widget build(BuildContext context) {
    final secondary =
        AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary);
    final window = book.returnWindow(store);
    final warranty = book.warranty(store);

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    store,
                    style: AppTextStyles.body
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('store-edit-${StorePolicy.key(store)}'),
                tooltip: 'Edit the policy for $store',
                icon: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => onEdit(''),
              ),
            ],
          ),
          Text('Returns: ${_window(window)}', style: AppTextStyles.bodySmall),
          const SizedBox(height: 2),
          Text(
            warranty.value == null
                ? 'Warranty: depends on the product'
                : 'Warranty: ${warranty.value!.label} · your policy',
            style: AppTextStyles.bodySmall,
          ),
          if (gaps.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              "Receipts from here usually don't include: "
              '${[for (final g in gaps) _gap(g)].join(', ')}.',
              key: ValueKey('store-gaps-${StorePolicy.key(store)}'),
              style: secondary,
            ),
          ],
          for (final seller in sellers) ...[
            const Divider(height: AppSpacing.md, color: AppColors.glassBorder),
            Row(
              children: [
                Expanded(
                  child: Text(
                    book.sellerReturnWindow(store, seller).value == null
                        ? "Sold by $seller · uses $store's policy"
                        : 'Sold by $seller · '
                            '${book.sellerReturnWindow(store, seller).value} '
                            'days, your policy',
                    style: secondary,
                  ),
                ),
                IconButton(
                  key: ValueKey(
                    'seller-edit-${StorePolicy.key(store)}-'
                    '${StorePolicy.key(seller)}',
                  ),
                  tooltip: 'Set a policy for $seller',
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () => onEdit(seller),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
