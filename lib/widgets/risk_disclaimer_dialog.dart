import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RiskDisclaimerDialog extends StatelessWidget {
  const RiskDisclaimerDialog({super.key});

  static const _message = 'Algorithmic trading involves substantial risk of loss. '
      'High leverage can magnify losses. Test on a Deriv-Demo account before connecting real funds.';

  static Future<void> showOnce(BuildContext context) async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool('risk_disclaimer_seen') ?? false) return;
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => const RiskDisclaimerDialog(),
    );
    await preferences.setBool('risk_disclaimer_seen', true);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Trading risk notice'),
        content: const Text(_message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('I UNDERSTAND'),
          ),
        ],
      );
}
