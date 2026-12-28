import 'package:cloud_firestore/cloud_firestore.dart';
import 'user_model.dart';

class TradeModel {
  const TradeModel({
    required this.id,
    required this.symbol,
    required this.type,
    required this.lot,
    required this.quality,
    required this.profit,
    required this.time,
    required this.ticket,
  });

  final String id;
  final String symbol;
  final String type;
  final double lot;
  final int quality;
  final double profit;
  final DateTime? time;
  final int ticket;

  factory TradeModel.fromDocument(
      QueryDocumentSnapshot<Map<String, dynamic>> document) {
    final data = document.data();
    return TradeModel(
      id: document.id,
      symbol: data['symbol'] as String? ?? 'XAUUSD',
      type: data['type'] as String? ?? 'BUY',
      lot: (data['lot'] as num?)?.toDouble() ?? 0,
      quality: (data['quality'] as num?)?.toInt() ?? 0,
      profit: (data['profit'] as num?)?.toDouble() ?? 0,
      time: timestampFrom(data['time'])?.toDate(),
      ticket: (data['ticket'] as num?)?.toInt() ?? 0,
    );
  }
}
