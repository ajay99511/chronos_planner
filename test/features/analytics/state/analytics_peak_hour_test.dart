import 'package:chronosky/features/analytics/state/analytics_provider.dart';
import 'package:flutter_test/flutter_test.dart';

/// The peak-hour label is shared by the Insights screen and the Profile
/// summary card; these pin the edges where a 12-hour clock is easy to get
/// wrong.
void main() {
  group('formatPeakHour', () {
    test('no data reads as N/A rather than inventing a peak', () {
      expect(AnalyticsProvider.formatPeakHour(const {}), 'N/A');
    });

    test('all-zero scores are not a finding', () {
      expect(AnalyticsProvider.formatPeakHour(const {9: 0, 14: 0}), 'N/A');
    });

    test('midnight and noon use 12, not 0', () {
      expect(AnalyticsProvider.formatPeakHour(const {0: 1}), '12 AM');
      expect(AnalyticsProvider.formatPeakHour(const {12: 1}), '12 PM');
    });

    test('picks the highest-scoring hour', () {
      expect(
        AnalyticsProvider.formatPeakHour(const {9: 0.4, 15: 0.9, 20: 0.2}),
        '3 PM',
      );
    });
  });
}
