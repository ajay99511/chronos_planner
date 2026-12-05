/// How a task's reminder reaches the user.
///
/// Stored by [name] in `tasks.reminder_style` and
/// `template_tasks.reminder_style`, so the names are part of the schema.
enum ReminderStyle {
  /// A notification with the reminder tone: a nudge, swiped away.
  notify(label: 'Notify', description: 'A notification with your tone'),

  /// An alarm: the chosen song loops over the lock screen until stopped.
  ring(label: 'Ring', description: 'Rings your song until you stop it');

  const ReminderStyle({required this.label, required this.description});

  final String label;
  final String description;

  /// Reads a stored name, falling back to [notify] — the quieter choice —
  /// for anything unrecognised, so a bad row never makes a task ring.
  static ReminderStyle fromName(String? stored) {
    for (final style in values) {
      if (style.name == stored) return style;
    }
    return notify;
  }
}
