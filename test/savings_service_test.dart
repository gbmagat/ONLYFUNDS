import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onlyfunds_v1/savings_service.dart';
import 'package:onlyfunds_v1/transaction_service.dart';

import 'support/fake_auth.dart';

void main() {
  late SavingsService savings;
  late TransactionService transactions;

  setUp(() {
    final firestore = FakeFirebaseFirestore();
    final auth = FakeAuth.signedIn('alice');
    savings = SavingsService(firestore: firestore, auth: auth);
    transactions = TransactionService(firestore: firestore, auth: auth);
  });

  Future<void> addIncome(double amount) => transactions.addTransaction(
        label: 'Allowance',
        category: 'Income/Allowance',
        amount: amount,
        type: 'income',
      );

  group('addSavingsGoal', () {
    test('adds to the category goal and the monthly target', () async {
      await savings.addSavingsGoal(category: 'Travel Fund', amount: 2000);
      await savings.addSavingsGoal(category: 'Travel Fund', amount: 500);
      await savings.addSavingsGoal(category: 'Emergency Fund', amount: 1000);

      expect(await savings.savedAmount('Travel Fund').first, 2500);
      expect(await savings.savedAmount('Emergency Fund').first, 1000);
      expect(await savings.currentTargetSavings().first, 3500);
    });

    test('keeps the target when a transaction is recorded afterwards',
        () async {
      await savings.addSavingsGoal(category: 'Travel Fund', amount: 2000);
      await addIncome(1000);

      expect(await savings.currentTargetSavings().first, 2000);
      expect(await transactions.currentMonthBalance().first, 1000);
    });
  });

  group('depositToSavings', () {
    test('moves money from the balance into savings', () async {
      await addIncome(5000);
      await savings.addSavingsGoal(category: 'Travel Fund', amount: 2000);
      await savings.depositToSavings(1500);

      expect(await transactions.currentMonthBalance().first, 3500);
      expect(await transactions.currentMonthExpense().first, 1500);
      expect(await savings.currentAmountSaved().first, 1500);
      expect(await savings.remainingToTarget().first, 500);

      final records = (await transactions.getUserTransactions().first)
          .docs
          .map((doc) => doc.data() as Map<String, dynamic>);
      expect(
        records.where(
            (record) => record['category'] == 'Funds' && record['type'] == 'expense'),
        hasLength(1),
      );
    });

    test('refuses a deposit larger than the balance', () async {
      await addIncome(500);
      await savings.addSavingsGoal(category: 'Travel Fund', amount: 2000);

      await expectLater(
        savings.depositToSavings(800),
        throwsA(isA<SavingsDepositException>().having((e) => e.message,
            'message', 'Deposit exceeds available balance (₱500.00)')),
      );
      expect(await savings.currentAmountSaved().first, 0);
      expect(await transactions.currentMonthBalance().first, 500);
    });

    test('refuses a deposit larger than the remaining goal', () async {
      await addIncome(5000);
      await savings.addSavingsGoal(category: 'Travel Fund', amount: 1000);
      await savings.depositToSavings(600);

      await expectLater(
        savings.depositToSavings(500),
        throwsA(isA<SavingsDepositException>().having((e) => e.message,
            'message', 'Deposit exceeds remaining goal (₱400.00)')),
      );
      expect(await savings.currentAmountSaved().first, 600);
      expect(await transactions.currentMonthBalance().first, 4400);
    });
  });
}
