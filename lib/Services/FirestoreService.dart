
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String get _uid {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('Please login first');
    }

    return user.uid;
  }

  CollectionReference<Map<String, dynamic>>
  get transactions {
    return _db
        .collection('users')
        .doc(_uid)
        .collection('transactions');
  }

  Future<void> addTransaction(
      Map<String, dynamic> data) async {
    await transactions.add(data);
  }

  Future<void> updateTransaction(
      String documentId,
      Map<String, dynamic> data) async {
    await transactions.doc(documentId).update(data);
  }

  Future<void> deleteTransaction(
      String documentId) async {
    await transactions.doc(documentId).delete();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>
  watchTransactions() {
    return transactions.snapshots();
  }
}
