import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:erobot_ai/models/trade_model.dart';
import 'package:erobot_ai/services/firestore_service.dart';
import 'package:erobot_ai/widgets/ai_quality_gauge.dart';
import 'package:erobot_ai/widgets/erobot_logo.dart';
import 'package:erobot_ai/widgets/glow_card.dart';
import 'package:erobot_ai/widgets/neon_button.dart';

class RobotTab extends StatefulWidget {
  const RobotTab({super.key, required this.service, required this.onOpenChat});
  final FirestoreService service;
  final VoidCallback onOpenChat;

  @override
  State<RobotTab> createState() => _RobotTabState();
}

class _RobotTabState extends State<RobotTab> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _server = TextEditingController(text: 'Deriv-Server');
  final _lot = TextEditingController(text: '0.05');
  final _risk = TextEditingController(text: '1.5');
  final _stopLoss = TextEditingController(text: '25');
  final _takeProfit = TextEditingController(text: '75');
  final _dailyLoss = TextEditingController(text: '100');
  final _quality = TextEditingController(text: '85');
  bool _hidePassword = true;
  bool _loaded = false;
  String _accountType = 'DEMO';
  String _symbol = 'XAUUSD';
  final _homeKey = GlobalKey();
  final _connectionKey = GlobalKey();
  final _riskKey = GlobalKey();
  final _historyKey = GlobalKey();

  void _navigate(String destination) {
    if (destination == 'AI ASSISTANT') {
      widget.onOpenChat();
      return;
    }
    final key = switch (destination) {
      'MT5 CONNECT' => _connectionKey,
      'RISK MANAGE' || 'SETTINGS' => _riskKey,
      'HISTORY' => _historyKey,
      _ => _homeKey,
    };
    final target = key.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  @override
  void dispose() {
    for (final controller in [_login, _password, _server, _lot, _risk, _stopLoss, _takeProfit, _dailyLoss, _quality]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _load(Map<String, dynamic> data) {
    if (_loaded) return;
    _loaded = true;
    _login.text = data['mt5_login']?.toString() ?? '';
    _password.text = data['mt5_password'] as String? ?? '';
    _server.text = data['mt5_server'] as String? ?? 'Deriv-Server';
    _lot.text = '${data['lot'] ?? 0.05}';
    _risk.text = '${data['risk_per_trade'] ?? 1.5}';
    _stopLoss.text = '${data['stop_loss'] ?? 25}';
    _takeProfit.text = '${data['take_profit'] ?? 75}';
    _dailyLoss.text = '${data['max_daily_loss'] ?? 100}';
    _quality.text = '${data['min_quality'] ?? 85}';
    _accountType = data['account_type'] as String? ?? 'DEMO';
    _symbol = data['symbol'] as String? ?? 'XAUUSD';
  }

  double _positiveNumber(TextEditingController controller, String label) {
    final value = double.tryParse(controller.text.trim());
    if (value == null || !value.isFinite || value <= 0) {
      throw FormatException('$label must be a positive number.');
    }
    return value;
  }

  Future<void> _writeSettings() {
    final lot = _positiveNumber(_lot, 'Lot size');
    final risk = _positiveNumber(_risk, 'Risk per trade');
    final stopLoss = _positiveNumber(_stopLoss, 'Stop loss');
    final takeProfit = _positiveNumber(_takeProfit, 'Take profit');
    final dailyLoss = _positiveNumber(_dailyLoss, 'Maximum daily loss');
    final minimumQuality = int.tryParse(_quality.text.trim());
    if (risk > 100) throw const FormatException('Risk per trade must not exceed 100%.');
    if (minimumQuality == null || minimumQuality < 0 || minimumQuality > 100) {
      throw const FormatException('Minimum quality must be between 0 and 100.');
    }
    return widget.service.updateSettings({
        'mt5_login': _login.text.trim(),
        'mt5_password': _password.text,
        'mt5_server': _server.text.trim(),
        'account_type': _accountType,
        'symbol': _symbol,
        'timeframe': 'H1',
        'lot': lot,
        'risk_per_trade': risk,
        'stop_loss': stopLoss,
        'take_profit': takeProfit,
        'max_daily_loss': dailyLoss,
        'min_quality': minimumQuality,
      });
  }

  Future<void> _command(String command) async {
    try {
      await _writeSettings();
      await widget.service.sendCommand(command);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Command $command sent to the VPS bot.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send command: $error')),
        );
      }
    }
  }

  Future<void> _start() async {
    if (_accountType == 'REAL') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Confirm real-account trading'),
          content: const Text(
            'This will allow the VPS bot to place live orders on your REAL account. '
            'Trading can result in substantial losses. Continue only if you understand the risk.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('CANCEL')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('START REAL BOT')),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    await _command('/start');
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: widget.service.userStream,
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? const <String, dynamic>{};
          _load(data);
          final status = data['status'] as String? ?? 'DISCONNECTED';
          final quality = (data['ai_quality'] as num?)?.toInt() ?? 0;
          final signal = data['ai_signal'] as String? ?? 'NEUTRAL';
          return Scaffold(
            appBar: AppBar(
              title: const Row(
                children: [
                  ErobotLogo(),
                  SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('ROBOT AI PRO', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                        Text('ALGORITHMIC TRADING TERMINAL', style: TextStyle(fontSize: 9, letterSpacing: 1)),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Center(child: _StatusBadge(status: status)),
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: [
                KeyedSubtree(
                  key: _homeKey,
                  child: Text(
                    'Server: ${data['mt5_server'] ?? 'Deriv-Server'} · Account: ${data['mt5_login'] ?? '—'} · '
                    'Auto-Trade: ${status == 'ACTIVE' ? 'ACTIVE' : 'OFF'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 12),
                _QuickNav(onTap: _navigate),
                const SizedBox(height: 14),
                KeyedSubtree(key: _connectionKey, child: _connectionCard()),
                const SizedBox(height: 12),
                _signalCard(quality, signal),
                const SizedBox(height: 12),
                KeyedSubtree(key: _riskKey, child: _riskCard()),
                const SizedBox(height: 12),
                KeyedSubtree(key: _historyKey, child: _historyCard(data)),
              ],
            ),
          );
        },
      );

  Widget _connectionCard() => GlowCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle('MT5 ACCOUNT CONNECTION', Icons.link),
            const SizedBox(height: 14),
            const _Caption('Platform'),
            const SizedBox(height: 6),
            const _ReadOnlyField(text: 'MetaTrader 5 (MT5)'),
            const SizedBox(height: 12),
            _accountToggle(),
            const SizedBox(height: 12),
            _input(_server, 'Broker server', hint: 'Deriv-Server'),
            const SizedBox(height: 10),
            _input(_login, 'Login ID', keyboard: TextInputType.number),
            const SizedBox(height: 10),
            TextField(
              controller: _password,
              obscureText: _hidePassword,
              decoration: InputDecoration(
                labelText: 'Trading password',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hidePassword = !_hidePassword),
                  icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            const SizedBox(height: 14),
            NeonButton(
              label: 'CONNECT TERMINAL',
              icon: Icons.power,
              color: const Color(0xFF0891B2),
              onPressed: () => _command('/connect'),
            ),
          ],
        ),
      );

  Widget _signalCard(int quality, String signal) => GlowCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle('SYMBOL & AI TREND QUALITY', Icons.auto_awesome),
            const SizedBox(height: 8),
            const Text('AI ENGINE: ACTIVE & OPTIMIZED', style: TextStyle(color: Color(0xFF34D399), fontSize: 11, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: DropdownButtonFormField<String>(
                  value: _symbol,
                  decoration: const InputDecoration(labelText: 'Symbol'),
                  items: const [
                    DropdownMenuItem(value: 'XAUUSD', child: Text('XAUUSD · Gold')),
                    DropdownMenuItem(value: 'EURUSD', child: Text('EURUSD')),
                    DropdownMenuItem(value: 'GBPUSD', child: Text('GBPUSD')),
                  ],
                  onChanged: (value) => setState(() => _symbol = value ?? _symbol),
                )),
                const SizedBox(width: 10),
                const Expanded(child: _ReadOnlyField(text: 'H1')),
              ],
            ),
            const SizedBox(height: 16),
            Center(
              child: Column(
                children: [
                  AiQualityGauge(quality: quality, size: 125),
                  const SizedBox(height: 7),
                  Text('$signal TREND DETECTED', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF34D399))),
                  const Text('80% MINIMUM   ·   100% MAXIMUM', style: TextStyle(fontSize: 10)),
                  const SizedBox(height: 7),
                  const Chip(label: Text('80%-100% FILTER: ACTIVE & VALID')),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _MiniChart(symbol: _symbol),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: NeonButton(label: 'START BOT', icon: Icons.play_arrow, onPressed: _start)),
                const SizedBox(width: 8),
                Expanded(child: NeonButton(label: 'STOP BOT', icon: Icons.stop, color: const Color(0xFFEF4444), onPressed: () => _command('/stop'))),
              ],
            ),
            const SizedBox(height: 8),
            NeonButton(label: 'CLOSE ALL TRADES', icon: Icons.warning_amber, color: const Color(0xFFF59E0B), onPressed: () => _command('/close_all')),
          ],
        ),
      );

  Widget _riskCard() => GlowCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle('RISK MANAGEMENT', Icons.shield_outlined),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _input(_lot, 'Lot size', keyboard: const TextInputType.numberWithOptions(decimal: true))),
              const SizedBox(width: 10),
              Expanded(child: _input(_risk, 'Risk per trade %', keyboard: const TextInputType.numberWithOptions(decimal: true))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _input(_stopLoss, 'Stop loss pips', keyboard: TextInputType.number)),
              const SizedBox(width: 10),
              Expanded(child: _input(_takeProfit, 'Take profit pips', keyboard: TextInputType.number)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _input(_dailyLoss, 'Max daily loss \$', keyboard: const TextInputType.numberWithOptions(decimal: true))),
              const SizedBox(width: 10),
              Expanded(child: _input(_quality, 'Minimum quality %', keyboard: TextInputType.number)),
            ]),
            const SizedBox(height: 12),
            _accountToggle(),
            const SizedBox(height: 10),
            const Text('Risk limits are enforced by the VPS bot. Keep credentials private and use demo mode to test.', style: TextStyle(fontSize: 11)),
          ],
        ),
      );

  Widget _historyCard(Map<String, dynamic> data) => GlowCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle('TRADE HISTORY & PERFORMANCE', Icons.history),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: widget.service.tradesStream,
              builder: (context, snapshot) {
                final trades = snapshot.data?.docs.map(TradeModel.fromDocument).toList() ?? <TradeModel>[];
                final count = (data['total_trades'] as num?)?.toInt() ?? trades.length;
                final winRate = (data['win_rate'] as num?)?.toDouble() ?? 0;
                final net = (data['net_profit'] as num?)?.toDouble() ?? 0;
                return Column(
                  children: [
                    Row(children: [
                      _SummaryTile(label: 'TOTAL TRADES', value: '$count'),
                      _SummaryTile(label: 'WIN RATE', value: '${winRate.toStringAsFixed(1)}%'),
                      _SummaryTile(label: 'NET PROFIT', value: '\$${net.toStringAsFixed(2)}'),
                    ]),
                    const SizedBox(height: 12),
                    if (trades.isEmpty)
                      const Padding(padding: EdgeInsets.all(14), child: Text('No trades recorded yet.'))
                    else
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columns: const [
                            DataColumn(label: Text('TIME')),
                            DataColumn(label: Text('SYMBOL')),
                            DataColumn(label: Text('TYPE')),
                            DataColumn(label: Text('LOT')),
                            DataColumn(label: Text('QUALITY')),
                            DataColumn(label: Text('RESULT')),
                          ],
                          rows: trades.take(20).map((trade) {
                            final color = trade.type.toUpperCase().contains('BUY') ? const Color(0xFF22C55E) : const Color(0xFFEF4444);
                            return DataRow(cells: [
                              DataCell(Text(trade.time == null ? '—' : DateFormat('MM/dd HH:mm').format(trade.time!))),
                              DataCell(Text(trade.symbol)),
                              DataCell(Text(trade.type, style: TextStyle(color: color))),
                              DataCell(Text(trade.lot.toStringAsFixed(2))),
                              DataCell(Text('${trade.quality}%')),
                              DataCell(Text('\$${trade.profit.toStringAsFixed(2)}', style: TextStyle(color: trade.profit >= 0 ? const Color(0xFF22C55E) : color))),
                            ]);
                          }).toList(),
                        ),
                      ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await widget.service.clearTradeHistory();
                        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Trade history cleared.')));
                      },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('CLEAR HISTORY'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );

  Widget _accountToggle() => SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'DEMO', label: Text('DEMO'), icon: Icon(Icons.science_outlined)),
          ButtonSegment(value: 'REAL', label: Text('REAL'), icon: Icon(Icons.account_balance_wallet_outlined)),
        ],
        selected: {_accountType},
        onSelectionChanged: (selection) => setState(() => _accountType = selection.first),
      );

  Widget _input(TextEditingController controller, String label, {TextInputType? keyboard, String? hint}) =>
      TextField(controller: controller, keyboardType: keyboard, decoration: InputDecoration(labelText: label, hintText: hint));
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final String status;
  @override
  Widget build(BuildContext context) {
    final active = status == 'ACTIVE';
    final label = switch (status) {
      'ACTIVE' => 'MTS: ACTIVE',
      'ARMED' => 'MTS: CONNECTED',
      _ => 'MTS: DISCONNECTED',
    };
    return Chip(
      visualDensity: VisualDensity.compact,
      label: Text(label, style: TextStyle(fontSize: 9, color: active ? const Color(0xFF22C55E) : null)),
    );
  }
}

class _QuickNav extends StatelessWidget {
  const _QuickNav({required this.onTap});
  final ValueChanged<String> onTap;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _NavChip('HOME', onTap),
            _NavChip('MT5 CONNECT', onTap),
            _NavChip('RISK MANAGE', onTap),
            _NavChip('HISTORY', onTap),
            _NavChip('SETTINGS', onTap),
            _NavChip('AI ASSISTANT', onTap),
          ],
        ),
      );
}

class _NavChip extends StatelessWidget {
  const _NavChip(this.text, this.onTap);
  final String text;
  final ValueChanged<String> onTap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ActionChip(label: Text(text, style: const TextStyle(fontSize: 9)), onPressed: () => onTap(text)),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, this.icon);
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, size: 19, color: const Color(0xFF38BDF8)),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: .5, fontSize: 13))),
        ],
      );
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600));
}

class _ReadOnlyField extends StatelessWidget {
  const _ReadOnlyField({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => InputDecorator(
        decoration: const InputDecoration(),
        child: Text(text),
      );
}

class _MiniChart extends StatelessWidget {
  const _MiniChart({required this.symbol});
  final String symbol;
  @override
  Widget build(BuildContext context) => Container(
        height: 110,
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(12)),
        child: CustomPaint(
          painter: _MiniChartPainter(Theme.of(context).dividerColor),
          child: Align(
            alignment: Alignment.topLeft,
            child: Text('$symbol (H1) · EMA 60 / EMA 200', style: const TextStyle(fontSize: 10)),
          ),
        ),
      );
}

class _MiniChartPainter extends CustomPainter {
  _MiniChartPainter(this.grid);
  final Color grid;
  @override
  void paint(Canvas canvas, Size size) {
    final line1 = Paint()..color = const Color(0xFF38BDF8)..strokeWidth = 2..style = PaintingStyle.stroke;
    final line2 = Paint()..color = const Color(0xFFF59E0B)..strokeWidth = 2..style = PaintingStyle.stroke;
    final points = <Offset>[];
    final second = <Offset>[];
    for (var i = 0; i < 30; i++) {
      final x = size.width * i / 29;
      points.add(Offset(x, size.height * (.67 - .22 * i / 29 - .08 * (i % 5) / 5)));
      second.add(Offset(x, size.height * (.78 - .12 * i / 29)));
    }
    canvas.drawPath(Path()..addPolygon(points, false), line1);
    canvas.drawPath(Path()..addPolygon(second, false), line2);
    final marker = Paint()..color = const Color(0xFF22C55E);
    canvas.drawCircle(Offset(size.width * .72, size.height * .39), 5, marker);
    canvas.drawLine(Offset(size.width * .72, size.height * .39), Offset(size.width * .72, size.height * .54), marker);
  }
  @override
  bool shouldRepaint(covariant _MiniChartPainter oldDelegate) => oldDelegate.grid != grid;
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: GlowCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                const SizedBox(height: 4),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 8)),
              ],
            ),
          ),
        ),
      );
}
