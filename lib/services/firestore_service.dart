import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  FirestoreService(this.uid) : _user = FirebaseFirestore.instance.collection('users').doc(uid);

  final String uid;
  final DocumentReference<Map<String, dynamic>> _user;

  Stream<DocumentSnapshot<Map<String, dynamic>>> get userStream => _user.snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> get tradesStream => _user
      .collection('trades')
      .orderBy('time', descending: true)
      .limit(100)
      .snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> get chatStream =>
      FirebaseFirestore.instance
          .collection('chat')
          .orderBy('time', descending: true)
          .limit(100)
          .snapshots();

  Future<void> updateSettings(Map<String, Object?> values) => _user.update({
        ...values,
        'updated_at': FieldValue.serverTimestamp(),
      });

  Future<void> sendCommand(String command) =>
      updateSettings({'command': command});

  Future<void> sendMessage(String text, String email) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    await FirebaseFirestore.instance.collection('chat').add({
      'uid': uid,
      'email': email,
      'text': trimmed,
      'time': FieldValue.serverTimestamp(),
    });
  }

  Future<void> clearTradeHistory() async {
    final trades = await _user.collection('trades').get();
    for (var start = 0; start < trades.docs.length; start += 450) {
      final batch = FirebaseFirestore.instance.batch();
      for (final trade in trades.docs.skip(start).take(450)) {
        batch.delete(trade.reference);
      }
      await batch.commit();
    }
  }
}
