import 'package:chronosky/design_system/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

/// Material's own widgets, as the app's theme draws them, measured from
/// what they actually render.
///
/// Each screen used to fix its buttons one by one (`foregroundColor:
/// AppColors.accentText`), and every screen that forgot shipped text at
/// 2.3–3.3:1 — the theme's indigo primary, or black on it — and an "Undo"
/// at 2.0:1. This holds the defaults themselves to WCAG AA (ADR 0018
/// amendment, 2026-12-24), so a new screen gets readable controls without
/// knowing to ask.
void main() {
  const aa = 4.5;

  /// Pumps [child] under the app's theme on the app's background.
  Future<BuildContext> pump(WidgetTester tester, Widget child) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return Center(child: child);
            },
          ),
        ),
      ),
    );
    return context;
  }

  /// The colour the text inside [of] is drawn in.
  Color textColor(WidgetTester tester, Finder of) => tester
      .widget<RichText>(
        find.descendant(of: of, matching: find.byType(RichText)).first,
      )
      .text
      .style!
      .color!;

  /// The fill of the first Material inside [of], over [under].
  Color fillOf(WidgetTester tester, Finder of, Color under) {
    final material = tester.widget<Material>(
      find.descendant(of: of, matching: find.byType(Material)).first,
    );
    final fill = material.color ?? Colors.transparent;
    return Color.alphaBlend(fill, under);
  }

  group('buttons, on the background and on a sheet or dialog', () {
    final buttons = <String, Widget>{
      'TextButton': TextButton(onPressed: () {}, child: const Text('Back')),
      'OutlinedButton':
          OutlinedButton(onPressed: () {}, child: const Text('Paste')),
      'FilledButton': FilledButton(onPressed: () {}, child: const Text('Add')),
      'ElevatedButton':
          ElevatedButton(onPressed: () {}, child: const Text('Save')),
    };
    for (final MapEntry(key: name, value: button) in buttons.entries) {
      for (final under in [AppColors.background, AppColors.surface]) {
        testWidgets(
            '$name on ${under == AppColors.surface ? 'surface' : 'background'}',
            (tester) async {
          await pump(tester, button);
          final finder = find.byType(button.runtimeType);
          final fill = fillOf(tester, finder, under);
          expect(
            _contrast(textColor(tester, finder), fill),
            greaterThanOrEqualTo(aa),
          );
        });
      }
    }
  });

  testWidgets('a snack bar and its action', (tester) async {
    final context = await pump(tester, const SizedBox());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Deleted "Kettle"'),
        action: SnackBarAction(label: 'Undo', onPressed: () {}),
      ),
    );
    await tester.pumpAndSettle();
    final bar = find.byType(SnackBar);
    final fill = fillOf(tester, bar, AppColors.background);
    expect(
      _contrast(textColor(tester, find.text('Deleted "Kettle"')), fill),
      greaterThanOrEqualTo(aa),
    );
    expect(
      _contrast(textColor(tester, find.byType(SnackBarAction)), fill),
      greaterThanOrEqualTo(aa),
    );
  });

  testWidgets(
      'a snack bar given the slate fill directly, as many screens do, '
      'still has a readable action', (tester) async {
    final context = await pump(tester, const SizedBox());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.surfaceLight,
        content: const Text('Marked "Lamp" returned'),
        action: SnackBarAction(label: 'Undo', onPressed: () {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      _contrast(
        textColor(tester, find.byType(SnackBarAction)),
        AppColors.surfaceLight,
      ),
      greaterThanOrEqualTo(aa),
    );
  });

  testWidgets('the date picker', (tester) async {
    final context = await pump(tester, const SizedBox());
    final d = DatePickerTheme.defaults(context);
    final bg = d.backgroundColor!;
    final selected = {WidgetState.selected};
    expect(
      _contrast(
        d.dayForegroundColor!.resolve(selected)!,
        d.dayBackgroundColor!.resolve(selected)!,
      ),
      greaterThanOrEqualTo(aa),
      reason: 'the chosen day',
    );
    expect(
      _contrast(d.todayForegroundColor!.resolve({})!, bg),
      greaterThanOrEqualTo(aa),
      reason: "today's date",
    );
    expect(
      _contrast(d.dayForegroundColor!.resolve({})!, bg),
      greaterThanOrEqualTo(aa),
      reason: 'other days',
    );
  });

  testWidgets('roles Material draws as text clear AA where it draws them',
      (tester) async {
    final context = await pump(tester, const SizedBox());
    final s = Theme.of(context).colorScheme;
    final pairs = <String, (Color, Color)>{
      // Text and outlined buttons, focused labels, links.
      'primary on background': (s.primary, AppColors.background),
      // Dialogs, sheets, menus.
      'primary on surface': (s.primary, s.surface),
      'primary on surfaceContainerHigh': (s.primary, s.surfaceContainerHigh),
      // Filled buttons, the checkbox tick, the selected day.
      'onPrimary on primary': (s.onPrimary, s.primary),
      // FABs, the time picker's selected hour.
      'onPrimaryContainer on primaryContainer': (
        s.onPrimaryContainer,
        s.primaryContainer
      ),
      // Selected chips.
      'onSecondaryContainer on secondaryContainer': (
        s.onSecondaryContainer,
        s.secondaryContainer
      ),
      'error on background': (s.error, AppColors.background),
    };
    for (final MapEntry(key: name, value: (fg, bg)) in pairs.entries) {
      expect(_contrast(fg, bg), greaterThanOrEqualTo(aa), reason: name);
    }
  });

  testWidgets('placeholder text is dimmer than typed text and still clears AA',
      (tester) async {
    final controller = TextEditingController(text: 'Kettle');
    addTearDown(controller.dispose);
    await pump(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 300,
            child: TextField(
              key: Key('hinted'),
              decoration: InputDecoration(hintText: 'e.g. Headphones'),
            ),
          ),
          SizedBox(
            width: 300,
            child: TextField(key: const Key('typed'), controller: controller),
          ),
        ],
      ),
    );
    final hint =
        tester.widget<Text>(find.text('e.g. Headphones')).style!.color!;
    final typed = tester
        .widget<EditableText>(
          find.descendant(
            of: find.byKey(const Key('typed')),
            matching: find.byType(EditableText),
          ),
        )
        .style
        .color!;
    for (final under in [AppColors.background, AppColors.surface]) {
      expect(_contrast(hint, under), greaterThanOrEqualTo(aa));
      // Visibly a placeholder: well short of the typed text's contrast.
      expect(
        _contrast(hint, under),
        lessThan(_contrast(typed, under) * 0.75),
      );
    }
  });

  testWidgets('control outlines and fills reach 3:1 against the background',
      (tester) async {
    final context = await pump(tester, const SizedBox());
    final s = Theme.of(context).colorScheme;
    // A checked checkbox, a selected radio, a focused field's border.
    expect(_contrast(s.primary, AppColors.background), greaterThanOrEqualTo(3));
    expect(_contrast(s.outline, AppColors.background), greaterThanOrEqualTo(3));
  });
}
