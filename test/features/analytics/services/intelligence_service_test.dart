import 'package:chronosky/features/analytics/services/intelligence_service.dart';
import 'package:chronosky/features/schedule/data/task_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = IntelligenceService();

  group('IntelligenceService', () {
    test('calculateEfficiency handles empty list', () {
      expect(service.calculateEfficiency([]), 0.0);
    });

    test('calculateEfficiency returns correct percentage', () {
      final tasks = [
        Task(
          id: '1',
          title: 'T1',
          startTime: '09:00',
          endTime: '10:00',
          type: TaskType.work,
          completed: true,
        ),
        Task(
          id: '2',
          title: 'T2',
          startTime: '10:00',
          endTime: '11:00',
          type: TaskType.work,
          completed: false,
        ),
      ];
      expect(service.calculateEfficiency(tasks), 50.0);
    });

    test('getEnergyPeaks calculates intensity correctly', () async {
      final history = [
        // 1 hour task, priority high, energy high -> weight 2.0
        Task(
          id: '1',
          title: 'H1',
          startTime: '08:00',
          endTime: '09:00',
          type: TaskType.work,
          priority: TaskPriority.high,
          energyLevel: TaskEnergyLevel.high,
          completed: true,
        ),
        // 30 min task, normal weight 1.0
        Task(
          id: '2',
          title: 'H2',
          startTime: '09:00',
          endTime: '09:30',
          type: TaskType.work,
          priority: TaskPriority.medium,
          energyLevel: TaskEnergyLevel.medium,
          completed: true,
        ),
      ];

      final peaks = await service.getEnergyPeaks(history);

      expect(peaks[8], 2.0); // 1.0 * 2.0 weight
      expect(peaks[9], 0.5); // 0.5 * 1.0 weight
      expect(peaks[10], 0.0);
    });

    test('getEnergyPeaks handles overnight tasks', () async {
      final history = [
        Task(
          id: '1',
          title: 'Night',
          startTime: '23:00',
          endTime: '01:00',
          type: TaskType.work,
          completed: true,
        ),
      ];

      final peaks = await service.getEnergyPeaks(history);

      expect(peaks[23], 1.0);
      expect(peaks[0], 1.0);
      expect(peaks[1], 0.0);
    });

    test('getEnergyPeaks ignores uncompleted tasks', () async {
      final history = [
        Task(
          id: '1',
          title: 'Skip',
          startTime: '09:00',
          endTime: '10:00',
          type: TaskType.work,
          completed: false,
        ),
      ];

      final peaks = await service.getEnergyPeaks(history);
      expect(peaks[9], 0.0);
    });
  });
  group('recommendTime', () {
    Map<int, double> peaks(Map<int, double> busy) =>
        {for (var h = 0; h < 24; h++) h: busy[h] ?? 0.0};

    test('with no history, suggests a sensible daytime hour per energy', () {
      expect(service.recommendTime(TaskEnergyLevel.high, {}), '09:00');
      expect(service.recommendTime(TaskEnergyLevel.medium, {}), '14:00');
      expect(service.recommendTime(TaskEnergyLevel.low, {}), '16:00');
      // A history with nothing completed is no history either.
      expect(service.recommendTime(TaskEnergyLevel.high, peaks({})), '09:00');
    });

    test('high energy goes to the busiest hour', () {
      expect(
        service.recommendTime(
          TaskEnergyLevel.high,
          peaks({9: 2, 10: 5, 15: 3}),
        ),
        '10:00',
      );
    });

    test('low and medium energy never land in the night', () {
      // Every night hour scores 0, the "quietest"; it used to suggest 00:00.
      final busyDay = peaks({for (var h = 8; h <= 19; h++) h: 3.0});
      for (final energy in [TaskEnergyLevel.low, TaskEnergyLevel.medium]) {
        final hour = int.parse(
          service.recommendTime(energy, busyDay).split(':').first,
        );
        expect(hour, inInclusiveRange(8, 19), reason: energy.name);
      }
    });

    test(
        'low energy takes the quietest daytime hour, nearest the '
        'afternoon on a tie', () {
      final p = peaks({9: 4, 10: 4, 11: 1, 13: 3, 14: 3, 15: 3, 16: 3});
      // 8, 12 and 17-19 tie at 0; 17 is nearest to 16:00.
      expect(service.recommendTime(TaskEnergyLevel.low, p), '17:00');
      expect(service.recommendTime(TaskEnergyLevel.medium, p), '12:00');
    });
  });
}
