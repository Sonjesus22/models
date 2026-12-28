import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:erobot_ai/models/user_model.dart';
import 'package:erobot_ai/services/firestore_service.dart';
import 'package:erobot_ai/widgets/ai_quality_gauge.dart';
import 'package:erobot_ai/widgets/erobot_logo.dart';
import 'package:erobot_ai/widgets/glow_card.dart';

class ChartTab extends StatelessWidget {
  const ChartTab({super.key, required this.service});

  final FirestoreService service;

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: service.userStream,
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? const <String, dynamic>{};
          final user = UserModel.fromMap(service.uid, data);
          final statusLabel = switch (user.status) {
            'ACTIVE' => 'MTS: ACTIVE',
            'ARMED' => 'MTS: CONNECTED',
            _ => 'MTS: DISCONNECTED',
          };
          return Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  const ErobotLogo(),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('E.ROBOT AI [PRO]', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        Text('ALGORITHMIC TRADING TERMINAL', style: TextStyle(fontSize: 9, letterSpacing: 1)),
                      ],
                    ),
                  ),
                  _StatusPill(text: statusLabel),
                ],
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                GlowCard(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(user.symbol, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                                const Text('H1 · Live market feed'),
                                const SizedBox(height: 12),
                                _SignalPill(signal: user.aiSignal),
                              ],
                            ),
                          ),
                          AiQualityGauge(quality: user.aiQuality),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _PriceChart(bars: user.chartBars, signal: user.aiSignal),
                      const SizedBox(height: 12),
                      const Wrap(
                        spacing: 16,
                        runSpacing: 8,
                        children: [
                          _Legend(color: Color(0xFF38BDF8), text: 'EMA 60'),
                          _Legend(color: Color(0xFFF59E0B), text: 'EMA 200'),
                          _Legend(color: Color(0xFF22C55E), text: 'AI BUY'),
                          _Legend(color: Color(0xFFEF4444), text: 'AI SELL'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.65,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  children: [
                    _StatCard(label: 'BALANCE', value: _money(user.balance), icon: Icons.account_balance_wallet),
                    _StatCard(label: 'PROFIT', value: _money(user.profit), icon: Icons.trending_up, green: true),
                    _StatCard(label: 'WIN RATE', value: '${user.winRate.toStringAsFixed(1)}%', icon: Icons.track_changes),
                    _StatCard(label: 'TOTAL TRADES', value: '${user.totalTrades}', icon: Icons.swap_vert),
                  ],
                ),
              ],
            ),
          );
        },
      );
}

String _money(double value) => NumberFormat.currency(symbol: r'$', decimalDigits: 2).format(value);

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(color: const Color(0x2222C55E), borderRadius: BorderRadius.circular(30)),
        child: Text(text, style: const TextStyle(color: Color(0xFF34D399), fontSize: 10, fontWeight: FontWeight.bold)),
      );
}

class _SignalPill extends StatelessWidget {
  const _SignalPill({required this.signal});
  final String signal;
  @override
  Widget build(BuildContext context) {
    final bullish = signal.contains('BUY');
    final neutral = signal == 'NEUTRAL';
    final color = neutral ? Colors.blueGrey : bullish ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(color: color.withValues(alpha: .14), borderRadius: BorderRadius.circular(30)),
      child: Text(signal, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12)),
    );
  }
}

class _PriceChart extends StatelessWidget {
  const _PriceChart({required this.bars, required this.signal});
  final List<Map<String, dynamic>> bars;
  final String signal;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 160,
            child: CustomPaint(
              painter: _CandlestickPainter(bars, signal, Theme.of(context).dividerColor),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 5, bottom: 3),
            child: Text('RSI (14)', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
          ),
          SizedBox(
            height: 48,
            child: CustomPaint(painter: _RsiChartPainter(bars, Theme.of(context).dividerColor)),
          ),
        ],
      );
}

class _CandlestickPainter extends CustomPainter {
  _CandlestickPainter(this.bars, this.signal, this.gridColor);
  final List<Map<String, dynamic>> bars;
  final String signal;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = gridColor.withValues(alpha: .18)..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (bars.isEmpty) return;
    final parsed = bars.map((bar) => (
      _num(bar['open']), _num(bar['high']), _num(bar['low']), _num(bar['close'])
    )).toList();
    final minPrice = parsed.map((candle) => candle.$3).reduce((a, b) => a < b ? a : b);
    final maxPrice = parsed.map((candle) => candle.$2).reduce((a, b) => a > b ? a : b);
    final range = (maxPrice - minPrice).abs();
    if (range == 0) return;
    final visible = parsed.length > 60 ? parsed.sublist(parsed.length - 60) : parsed;
    final candleWidth = size.width / visible.length * .55;
    double y(double value) => size.height - (value - minPrice) / range * size.height;
    for (var i = 0; i < visible.length; i++) {
      final candle = visible[i];
      final x = (i + .5) * size.width / visible.length;
      final rising = candle.$4 >= candle.$1;
      final paint = Paint()
        ..color = rising ? const Color(0xFF22C55E) : const Color(0xFFEF4444)
        ..strokeWidth = 1.2;
      canvas.drawLine(Offset(x, y(candle.$2)), Offset(x, y(candle.$3)), paint);
      final openY = y(candle.$1);
      final closeY = y(candle.$4);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(x, (openY + closeY) / 2),
          width: candleWidth,
          height: (openY - closeY).abs().clamp(1.0, size.height).toDouble(),
        ),
        paint..style = PaintingStyle.fill,
      );
    }
    _drawEma(canvas, parsed, 60, const Color(0xFF38BDF8), y, size);
    _drawEma(canvas, parsed, 200, const Color(0xFFF59E0B), y, size);
    if (signal.contains('BUY') || signal.contains('SELL')) {
      final bullish = signal.contains('BUY');
      final x = size.width - candleWidth / 2;
      final pointY = y(visible.last.$4);
      final marker = Paint()..color = bullish ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
      canvas.drawCircle(Offset(x, pointY), 5, marker);
      final direction = bullish ? -1.0 : 1.0;
      canvas.drawLine(Offset(x, pointY), Offset(x, pointY + direction * 13), marker..strokeWidth = 2);
    }
  }

  void _drawEma(
    Canvas canvas,
    List<(double, double, double, double)> candles,
    int period,
    Color color,
    double Function(double) y,
    Size size,
  ) {
    final alpha = 2 / (period + 1);
    var current = candles.first.$4;
    final points = <Offset>[];
    final visibleCount = candles.length > 60 ? 60 : candles.length;
    final firstVisible = candles.length - visibleCount;
    for (var index = 0; index < candles.length; index++) {
      current = alpha * candles[index].$4 + (1 - alpha) * current;
      if (index >= firstVisible) {
        points.add(Offset(
          (index - firstVisible + .5) * size.width / visibleCount,
          y(current),
        ));
      }
    }
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(path, Paint()..color = color..strokeWidth = 1.7..style = PaintingStyle.stroke);
    }
  }

  double _num(Object? value) => value is num ? value.toDouble() : 0;
  @override
  bool shouldRepaint(covariant _CandlestickPainter oldDelegate) =>
      oldDelegate.bars != bars || oldDelegate.signal != signal || oldDelegate.gridColor != gridColor;
}

class _RsiChartPainter extends CustomPainter {
  _RsiChartPainter(this.bars, this.gridColor);
  final List<Map<String, dynamic>> bars;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    final guide = Paint()
      ..color = gridColor.withValues(alpha: .35)
      ..strokeWidth = 1;
    for (final threshold in [30.0, 70.0]) {
      final y = size.height * (1 - threshold / 100);
      canvas.drawLine(Offset.zero.translate(0, y), Offset(size.width, y), guide);
    }
    if (bars.length < 15) return;
    final closes = bars.map((bar) => bar['close'] is num ? (bar['close'] as num).toDouble() : 0.0).toList();
    final values = <double>[];
    for (var index = 14; index < closes.length; index++) {
      var gains = 0.0;
      var losses = 0.0;
      for (var step = index - 13; step <= index; step++) {
        final change = closes[step] - closes[step - 1];
        if (change >= 0) {
          gains += change;
        } else {
          losses -= change;
        }
      }
      final averageGain = gains / 14;
      final averageLoss = losses / 14;
      values.add(averageLoss == 0
          ? (averageGain == 0 ? 50 : 100)
          : 100 - 100 / (1 + averageGain / averageLoss));
    }
    final visible = values.length > 60 ? values.sublist(values.length - 60) : values;
    if (visible.length < 2) return;
    final path = Path();
    for (var index = 0; index < visible.length; index++) {
      final point = Offset(
        index * size.width / (visible.length - 1),
        size.height * (1 - visible[index] / 100),
      );
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF38BDF8)
        ..strokeWidth = 1.8
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _RsiChartPainter oldDelegate) =>
      oldDelegate.bars != bars || oldDelegate.gridColor != gridColor;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 5), Text(text, style: const TextStyle(fontSize: 10))],
      );
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, required this.icon, this.green = false});
  final String label;
  final String value;
  final IconData icon;
  final bool green;
  @override
  Widget build(BuildContext context) => GlowCard(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, size: 20, color: green ? const Color(0xFF22C55E) : const Color(0xFF38BDF8)),
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(label, style: const TextStyle(fontSize: 10, letterSpacing: 1)),
          ],
        ),
      );
}
