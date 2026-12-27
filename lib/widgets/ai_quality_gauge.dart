import 'package:flutter/material.dart';

class AiQualityGauge extends StatelessWidget {
  const AiQualityGauge({super.key, required this.quality, this.size = 108});

  final int quality;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(
                value: quality.clamp(0, 100) / 100,
                strokeWidth: 8,
                backgroundColor: Theme.of(context).dividerColor.withValues(alpha: .25),
                color: const Color(0xFF22D3EE),
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$quality%', style: TextStyle(fontSize: size * .23, fontWeight: FontWeight.bold)),
                const Text('QUALITY', style: TextStyle(fontSize: 9, letterSpacing: 1)),
              ],
            ),
          ],
        ),
      );
}
