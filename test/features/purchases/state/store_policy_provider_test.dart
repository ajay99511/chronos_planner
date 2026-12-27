import 'package:chronosky/core/logger.dart';
import 'package:chronosky/core/result.dart';
import 'package:chronosky/features/purchases/data/store_policy.dart';
import 'package:chronosky/features/purchases/state/store_policy_provider.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/fake_store_policy_repository.dart';

class _Unreadable extends FakeStorePolicyRepository {
  @override
  Stream<List<StorePolicy>> watchAll() =>
      Stream.error(StateError('disk unavailable'));
}

class _RecordingLogger extends NoOpLogger {
  final List<String> errors = [];

  @override
  void error(String message, [Object? error, StackTrace? stackTrace]) =>
      errors.add(message);
}

void main() {
  test('the book follows what is saved and removed', () async {
    final provider = StorePolicyProvider(FakeStorePolicyRepository());
    addTearDown(provider.dispose);
    await pumpEventQueue();
    expect(provider.book.returnWindow('Costco').source, ValueSource.typical);

    final saved = await provider.save(
      const StorePolicy(store: 'Costco', returnWindowDays: 45),
    );
    expect(saved, isA<Success<void>>());
    await pumpEventQueue();
    expect(
      provider.book.returnWindow('costco'),
      const Sourced(45, ValueSource.yourPolicy),
    );

    await provider.remove('Costco');
    await pumpEventQueue();
    expect(provider.book.returnWindow('Costco').source, ValueSource.typical);
  });

  test('unreadable policies fall back to typical ones, and are logged',
      () async {
    final logger = _RecordingLogger();
    final provider = StorePolicyProvider(_Unreadable(), logger: logger);
    addTearDown(provider.dispose);
    await pumpEventQueue();

    expect(provider.book.confirmed, isEmpty);
    expect(provider.book.returnWindow('Target').source, ValueSource.typical);
    expect(logger.errors, ['Could not read store policies']);
  });
}
