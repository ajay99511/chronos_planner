import 'dart:async';
import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every enabled node announced as a button can be activated by assistive
/// technology: it has a tap (or long-press) action.
///
/// Flutter's own guidelines check that tappable things are labelled, not
/// that labelled buttons are tappable. A `Semantics(button: true,
/// excludeSemantics: true)` wrapper, used to give a custom button a clean
/// label, also drops the child's tap action. TalkBack then announces
/// "Add receipt, button" and a double-tap does nothing. Found on a device
/// with `uiautomator dump` on 2026-12-26; this keeps it found.
class ActionableButtonsGuideline extends AccessibilityGuideline {
  const ActionableButtonsGuideline();

  @override
  String get description =>
      'Every enabled button can be activated by assistive technology';

  @override
  FutureOr<Evaluation> evaluate(WidgetTester tester) {
    var result = const Evaluation.pass();
    for (final view in tester.binding.renderViews) {
      final root = view.owner?.semanticsOwner?.rootSemanticsNode;
      if (root == null) continue;
      void visit(SemanticsNode node) {
        if (!node.isMergedIntoParent && !node.isInvisible) {
          final data = node.getSemanticsData();
          final flags = data.flagsCollection;
          final disabled = flags.isEnabled == Tristate.isFalse;
          final actionable = data.hasAction(SemanticsAction.tap) ||
              data.hasAction(SemanticsAction.longPress);
          if (flags.isButton && !disabled && !actionable) {
            result += Evaluation.fail(
              'Button "${data.label}" (${node.rect}) has no tap action: '
              'a screen reader announces it but cannot activate it.\n',
            );
          }
        }
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      visit(root);
    }
    return result;
  }
}

/// The guideline, for `meetsGuideline`.
const actionableButtonsGuideline = ActionableButtonsGuideline();
