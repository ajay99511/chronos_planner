import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:chronosky/features/schedule/ui/task_type_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Categories must stay tellable apart: by colour for sighted users, by name
/// for everyone else.
void main() {
  test('every category has its own colour, gradient end, emoji and icon', () {
    for (final pick in <Object Function(TaskType)>[
      (t) => t.color,
      (t) => t.glowColor,
      (t) => t.emoji,
      (t) => t.icon,
      (t) => t.label,
    ]) {
      expect(
        TaskType.values.map(pick).toSet(),
        hasLength(TaskType.values.length),
      );
    }
  });

  testWidgets('the badge is decorative: the emoji is not announced',
      (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: TaskTypeBadge(type: TaskType.health),
      ),
    );
    expect(find.bySemanticsLabel('💪'), findsNothing);
    semantics.dispose();
  });
}
