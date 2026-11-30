import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TransactionService {
  /// Uses the app's Firebase instances unless others are passed in, as the
  /// tests do.
  TransactionService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  /// Add a transaction and update the monthly summary
  Future<void> addTransaction({
    required String label,
    required String category,
    String? description,
    required double amount,
    required String type, // "income" or "expense"
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception("No user logged in");

    final String monthId = _getMonthId();
    final DateTime now = DateTime.now();

    // References
    final monthRef = _firestore
        .collection("users")
        .doc(user.uid)
        .collection("monthly_records")
        .doc(monthId);

    final summaryRef = monthRef.collection("summary").doc("record");

    // Generated up front so the record and the summary change can be written
    // in the same Firestore transaction.
    final recordRef = monthRef.collection("transactions").doc();

    // Check the balance, add the record, and update the monthly summary in one
    // Firestore transaction. As separate steps, two quick expenses could both
    // pass the balance check, and a failed summary update left a record that
    // the monthly totals never counted. Firestore may run this more than once
    // if the summary changes meanwhile; the fixed record ID keeps that safe.
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(summaryRef);
      final data = snapshot.data() ?? <String, dynamic>{};
      double totalIncome = (data["totalIncome"] ?? 0).toDouble();
      double totalExpense = (data["totalExpense"] ?? 0).toDouble();
      final double currentBalance = (data["balance"] ?? 0).toDouble();

      if (type == "expense" && amount > currentBalance) {
        throw Exception(
            "Insufficient balance. Cannot record expense greater than current balance.");
      }

      if (type == "income") {
        totalIncome += amount;
      } else {
        totalExpense += amount;
      }
      final newBalance =
          (totalIncome - totalExpense).clamp(0, double.infinity);

      transaction.set(recordRef, {
        "label": label,
        "category": category,
        "description": description ?? '',
        "amount": amount,
        "type": type,
        "date_added": now,
      });

      // Merge, so the savings fields kept in the same document survive.
      transaction.set(summaryRef, {
        "totalIncome": totalIncome,
        "totalExpense": totalExpense,
        "balance": newBalance,
        if (!snapshot.exists) "targetSavings": 0.0,
        if (!snapshot.exists) "amountSaved": 0.0,
        "lastUpdated": now,
      }, SetOptions(merge: true));
    });
  }

  /// Get transactions for the current month only
  Stream<QuerySnapshot> getUserTransactions() {
    final user = _auth.currentUser;
    if (user == null) throw Exception("No user logged in");

    return _firestore
        .collection("users")
        .doc(user.uid)
        .collection("monthly_records")
        .doc(_getMonthId())
        .collection("transactions")
        .orderBy("date_added", descending: true)
        .snapshots();
  }

  /// Streams for current month's totals in summary/record
  Stream<double> currentMonthBalance() => _getSummaryField("balance");
  Stream<double> currentMonthIncome() => _getSummaryField("totalIncome");
  Stream<double> currentMonthExpense() => _getSummaryField("totalExpense");
  Stream<double> currentMonthTargetSavings() => _getSummaryField("targetSavings");
  Stream<double> currentMonthAmountSaved() => _getSummaryField("amountSaved");

  Stream<double> _getSummaryField(String field) {
    final user = _auth.currentUser;
    if (user == null) throw Exception("No user logged in");

    return _firestore
        .collection("users")
        .doc(user.uid)
        .collection("monthly_records")
        .doc(_getMonthId())
        .collection("summary")
        .doc("record")
        .snapshots()
        .map((doc) {
      if (!doc.exists) return 0.0;
      final data = doc.data() as Map<String, dynamic>;
      return (data[field] ?? 0).toDouble();
    });
  }

  String _getMonthId() {
    final now = DateTime.now();
    return "${now.year}-${now.month.toString().padLeft(2, '0')}";
  }
}