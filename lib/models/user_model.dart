import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  const UserModel({
    required this.uid,
    required this.status,
    required this.symbol,
    required this.balance,
    required this.profit,
    required this.netProfit,
    required this.winRate,
    required this.totalTrades,
    required this.aiQuality,
    required this.aiSignal,
    required this.chartBars,
    required this.accountType,
    required this.server,
    required this.login,
  });

  final String uid;
  final String status;
  final String symbol;
  final double balance;
  final double profit;
  final double netProfit;
  final double winRate;
  final int totalTrades;
  final int aiQuality;
  final String aiSignal;
  final List<Map<String, dynamic>> chartBars;
  final String accountType;
  final String server;
  final String login;

  factory UserModel.fromMap(String uid, Map<String, dynamic> data) {
    final bars = data['chart_bars'];
    return UserModel(
      uid: uid,
      status: data['status'] as String? ?? 'DISCONNECTED',
      symbol: data['symbol'] as String? ?? 'XAUUSD',
      balance: _number(data['balance']),
      profit: _number(data['profit']),
      netProfit: _number(data['net_profit']),
      winRate: _number(data['win_rate']),
      totalTrades: (data['total_trades'] as num?)?.toInt() ?? 0,
      aiQuality: (data['ai_quality'] as num?)?.toInt() ?? 0,
      aiSignal: data['ai_signal'] as String? ?? 'NEUTRAL',
      chartBars: bars is List
          ? bars.whereType<Map>().map((bar) => Map<String, dynamic>.from(bar)).toList()
          : const [],
      accountType: data['account_type'] as String? ?? 'DEMO',
      server: data['mt5_server'] as String? ?? 'Deriv-Server',
      login: data['mt5_login']?.toString() ?? '',
    );
  }

  static double _number(Object? value) =>
      value is num ? value.toDouble() : 0;
}

Timestamp? timestampFrom(Object? value) => switch (value) {
      Timestamp timestamp => timestamp,
      DateTime date => Timestamp.fromDate(date),
      _ => null,
    };
