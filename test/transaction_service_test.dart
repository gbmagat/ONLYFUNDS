import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlyfunds_v1/transaction_service.dart';

import 'support/fake_auth.dart';

void main() {
  late FakeFirebaseFirestore firestore;
  late TransactionService service;

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = TransactionService(
      firestore: firestore,
      auth: FakeAuth.signedIn('alice'),
    );
  });

  Future<void> add(String type, double amount, {String label = 'Item'}) =>
      service.addTransaction(
        label: label,
        category: 'Other',
        amount: amount,
        type: type,
      );

  // The month document the service writes to, in the same YYYY-MM form.
  String monthId() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}';
  }

  group('addTransaction', () {
    test('records income and raises the balance', () async {
      await add('income', 1500, label: 'Allowance');

      expect(await service.currentMonthIncome().first, 1500);
      expect(await service.currentMonthExpense().first, 0);
      expect(await service.currentMonthBalance().first, 1500);

      final records = (await service.getUserTransactions().first).docs;
      expect(records, hasLength(1));
      final record = records.single.data() as Map<String, dynamic>;
      expect(record['label'], 'Allowance');
      expect(record['type'], 'income');
      expect(record['amount'], 1500);
      expect(record['description'], '');
    });

    test('records an expense within the balance and lowers it', () async {
      await add('income', 1000);
      await add('expense', 400);

      expect(await service.currentMonthExpense().first, 400);
      expect(await service.currentMonthBalance().first, 600);
      expect((await service.getUserTransactions().first).docs, hasLength(2));
    });

    test('rejects an expense larger than the balance and saves nothing',
        () async {
      await add('income', 300);

      await expectLater(
        add('expense', 500),
        throwsA(predicate((e) => '$e'.contains('Insufficient balance'))),
      );
      expect(await service.currentMonthBalance().first, 300);
      expect(await service.currentMonthExpense().first, 0);
      expect((await service.getUserTransactions().first).docs, hasLength(1));
    });

    test('creates the month summary with zero savings fields', () async {
      await add('income', 100);

      final summary = await firestore
          .doc('users/alice/monthly_records/${monthId()}/summary/record')
          .get();
      expect(summary.data(), containsPair('targetSavings', 0.0));
      expect(summary.data(), containsPair('amountSaved', 0.0));
    });

    test('fails when nobody is signed in', () async {
      final signedOut =
          TransactionService(firestore: firestore, auth: FakeAuth());

      await expectLater(
        signedOut.addTransaction(
          label: 'Lunch',
          category: 'Food',
          amount: 50,
          type: 'expense',
        ),
        throwsA(predicate((e) => '$e'.contains('No user logged in'))),
      );
    });
  });
}
