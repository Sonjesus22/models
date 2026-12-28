import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class SessionService {
  SessionService._();

  static final SessionService instance = SessionService._();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<String> ensureSession() async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
    if (user == null) {
      throw StateError('Firebase did not create an anonymous user session.');
    }

    final reference = _firestore.collection('users').doc(user.uid);
    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(reference);
      if (!snapshot.exists) {
        transaction.set(reference, {
          'email': 'guest_${user.uid}',
          'mt5_login': '',
          'mt5_password': '',
          'mt5_server': 'Deriv-Server',
          'account_type': 'DEMO',
          'status': 'DISCONNECTED',
          'command': '',
          'symbol': 'XAUUSD',
          'timeframe': 'H1',
          'lot': 0.05,
          'risk_per_trade': 1.5,
          'stop_loss': 25,
          'take_profit': 75,
          'max_daily_loss': 100.0,
          'min_quality': 85,
          'balance': 0.0,
          'profit': 0.0,
          'net_profit': 0.0,
          'win_rate': 0.0,
          'total_trades': 0,
          'ai_quality': 0,
          'ai_signal': 'NEUTRAL',
          'chart_bars': <Map<String, dynamic>>[],
          'fcm_token': '',
          'created_at': FieldValue.serverTimestamp(),
          'updated_at': FieldValue.serverTimestamp(),
        });
      }
    });
    return user.uid;
  }
}
