import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:erobot_ai/widgets/erobot_logo.dart';
import 'package:erobot_ai/widgets/glow_card.dart';

class PersonalPreviewScreen extends StatefulWidget {
  const PersonalPreviewScreen({super.key});

  @override
  State<PersonalPreviewScreen> createState() => _PersonalPreviewScreenState();
}

class _PersonalPreviewScreenState extends State<PersonalPreviewScreen> {
  int _tab = 0;
  String _symbol = 'XAUUSD';
  String _account = 'DEMO';
  String _saved = 'Local preview — not connected';

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _symbol = preferences.getString('preview_symbol') ?? _symbol;
      _account = preferences.getString('preview_account') ?? _account;
    });
  }

  Future<void> _savePreferences() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('preview_symbol', _symbol);
    await preferences.setString('preview_account', _account);
    if (mounted) setState(() => _saved = 'Preferences saved on this phone');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              ErobotLogo(),
              SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('E.ROBOT AI [PRO]', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text('PERSONAL PREVIEW', style: TextStyle(fontSize: 9, letterSpacing: 1)),
                ],
              ),
            ],
          ),
        ),
        body: IndexedStack(
          index: _tab,
          children: [
            _chart(),
            _robot(),
            _chat(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (index) => setState(() => _tab = index),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.candlestick_chart), label: 'Chart'),
            NavigationDestination(icon: Icon(Icons.smart_toy_outlined), label: 'Robot'),
            NavigationDestination(icon: Icon(Icons.forum_outlined), label: 'Chat'),
          ],
        ),
      );

  Widget _chart() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _notice(),
          const SizedBox(height: 12),
          GlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$_symbol · H1', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                const Text('Live prices and technical indicators appear after Firebase and the Windows MT5 bot are configured.'),
                const SizedBox(height: 22),
                const Center(
                  child: Icon(Icons.show_chart, size: 84, color: Color(0xFF38BDF8)),
                ),
                const SizedBox(height: 18),
                const Text('EMA 60   ·   EMA 200   ·   RSI (14)'),
                const SizedBox(height: 12),
                const Text('AI SIGNAL: UNAVAILABLE OFFLINE', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Expanded(child: _Metric(label: 'BALANCE', value: '—')),
              SizedBox(width: 8),
              Expanded(child: _Metric(label: 'PROFIT', value: '—')),
            ],
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              Expanded(child: _Metric(label: 'WIN RATE', value: '—')),
              SizedBox(width: 8),
              Expanded(child: _Metric(label: 'TRADES', value: '—')),
            ],
          ),
        ],
      );

  Widget _robot() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _notice(),
          const SizedBox(height: 12),
          GlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('MT5 CONNECTION', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: .5)),
                const SizedBox(height: 8),
                const Text(
                  'Terminal connections and trading are disabled in this Firebase-free personal preview. '
                  'Your MT5 password is not collected or stored by preview mode.',
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: _account,
                  decoration: const InputDecoration(labelText: 'Account mode'),
                  items: const [
                    DropdownMenuItem(value: 'DEMO', child: Text('DEMO')),
                    DropdownMenuItem(value: 'REAL', child: Text('REAL')),
                  ],
                  onChanged: (value) => setState(() => _account = value ?? _account),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _symbol,
                  decoration: const InputDecoration(labelText: 'Symbol'),
                  items: const [
                    DropdownMenuItem(value: 'XAUUSD', child: Text('XAUUSD · Gold')),
                    DropdownMenuItem(value: 'EURUSD', child: Text('EURUSD')),
                    DropdownMenuItem(value: 'GBPUSD', child: Text('GBPUSD')),
                  ],
                  onChanged: (value) => setState(() => _symbol = value ?? _symbol),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _savePreferences,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('SAVE LOCAL PREFERENCES'),
                  ),
                ),
                const SizedBox(height: 8),
                Text(_saved, style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 16),
                const _DisabledCommand(label: 'CONNECT TERMINAL'),
                const SizedBox(height: 8),
                const _DisabledCommand(label: 'START BOT'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const GlowCard(
            child: Text(
              'To enable account connections, real-time stats, trade execution, chat, and notifications, '
              'configure Firebase for this Android app and run the Windows VPS bot. '
              'Do not trade real funds from this offline preview.',
            ),
          ),
        ],
      );

  Widget _chat() => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _notice(),
          const SizedBox(height: 12),
          const GlowCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('AI ASSISTANT', style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(height: 10),
                Text('Chat is unavailable in offline preview mode. Firebase and the VPS worker provide live market analysis.'),
              ],
            ),
          ),
        ],
      );

  Widget _notice() => const GlowCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.cloud_off_outlined, color: Color(0xFFF59E0B)),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Personal preview mode: Firebase is not configured. This app does not connect to a terminal or place trades.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => GlowCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 10)),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
      );
}

class _DisabledCommand extends StatelessWidget {
  const _DisabledCommand({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: null,
          icon: const Icon(Icons.cloud_off),
          label: Text(label),
        ),
      );
}
