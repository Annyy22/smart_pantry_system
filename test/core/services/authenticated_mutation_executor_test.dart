import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:smart_pantry_system/core/services/authenticated_mutation_executor.dart';

void main() {
  const executor = AuthenticatedMutationExecutor();

  group('AuthenticatedMutationExecutor', () {
    test('runs action without refresh when session is already fresh', () async {
      var calls = 0;
      var refreshCalls = 0;

      final result = await executor.run<int>(
        ensureFreshSession: () async => true,
        refreshAfterJwtRejection: () async {
          refreshCalls++;
          return true;
        },
        action: () async => ++calls,
      );

      expect(result, 1);
      expect(calls, 1);
      expect(refreshCalls, 0);
    });

    test('refreshes and retries once after an expired JWT response', () async {
      var calls = 0;
      var refreshCalls = 0;

      final result = await executor.run<String>(
        ensureFreshSession: () async => true,
        refreshAfterJwtRejection: () async {
          refreshCalls++;
          return true;
        },
        action: () async {
          calls++;
          if (calls == 1) throw Exception('JWT expired');
          return 'saved';
        },
      );

      expect(result, 'saved');
      expect(calls, 2);
      expect(refreshCalls, 1);
    });

    test('does not retry unrelated server errors', () async {
      var calls = 0;
      var refreshCalls = 0;

      await expectLater(
        executor.run<void>(
          ensureFreshSession: () async => true,
          refreshAfterJwtRejection: () async {
            refreshCalls++;
            return true;
          },
          action: () async {
            calls++;
            throw Exception('row-level security policy violation');
          },
        ),
        throwsA(isA<Exception>()),
      );

      expect(calls, 1);
      expect(refreshCalls, 0);
    });

    test('fails clearly when there is no valid session', () async {
      var calls = 0;

      await expectLater(
        executor.run<void>(
          ensureFreshSession: () async => false,
          refreshAfterJwtRejection: () async => true,
          action: () async { calls++; },
        ),
        throwsA(isA<AuthException>()),
      );

      expect(calls, 0);
    });

    test('does not retry when refreshing after JWT rejection fails', () async {
      var calls = 0;

      await expectLater(
        executor.run<void>(
          ensureFreshSession: () async => true,
          refreshAfterJwtRejection: () async => false,
          action: () async {
            calls++;
            throw Exception('JWT expired');
          },
        ),
        throwsA(isA<AuthException>()),
      );

      expect(calls, 1);
    });

    test('recognises expired JWT responses only', () {
      expect(
        AuthenticatedMutationExecutor.isExpiredJwtError(
          Exception('JWT expired'),
        ),
        isTrue,
      );
      expect(
        AuthenticatedMutationExecutor.isExpiredJwtError(
          Exception('PGRST301'),
        ),
        isTrue,
      );
      expect(
        AuthenticatedMutationExecutor.isExpiredJwtError(
          Exception('permission denied'),
        ),
        isFalse,
      );
    });
  });
}
