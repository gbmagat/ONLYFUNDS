import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';

/// A [FakeFirebaseFirestore] whose transactions behave like real Firestore.
///
/// In fake_cloud_firestore 4.1.0+1, a transaction's `set` ignores its
/// [SetOptions], so a merge replaces the whole document, and it does not wait
/// for the write, so `runTransaction` returns before the data is saved. This
/// version holds the writes until the transaction body finishes, then applies
/// them in order, with their options, before returning. If the body throws,
/// nothing is written, as in Firestore.
class TransactionalFakeFirestore extends FakeFirebaseFirestore {
  @override
  Future<T> runTransaction<T>(TransactionHandler<T> transactionHandler,
      {Duration timeout = const Duration(seconds: 30),
      int maxAttempts = 5}) async {
    final transaction = _BufferedTransaction();
    final result = await transactionHandler(transaction);
    for (final write in transaction.writes) {
      await write();
    }
    return result;
  }
}

class _BufferedTransaction implements Transaction {
  final List<Future<void> Function()> writes = [];

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
      DocumentReference<T> documentReference) {
    if (writes.isNotEmpty) {
      throw StateError(
          'Firestore transactions require all reads before any writes.');
    }
    return documentReference.get();
  }

  @override
  Transaction set<T>(DocumentReference<T> documentReference, T data,
      [SetOptions? options]) {
    writes.add(() => documentReference.set(data, options));
    return this;
  }

  @override
  Transaction update(
      DocumentReference documentReference, Map<Object, Object?> data) {
    writes.add(() => documentReference.update(data));
    return this;
  }

  @override
  Transaction delete(DocumentReference documentReference) {
    writes.add(() => documentReference.delete());
    return this;
  }
}
