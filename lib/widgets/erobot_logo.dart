import 'package:flutter/material.dart';

class ErobotLogo extends StatelessWidget {
  const ErobotLogo({super.key, this.size = 42});

  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      dark ? 'assets/logo_dark.png' : 'assets/logo_light.png',
      width: size,
      height: size,
      errorBuilder: (context, error, stackTrace) => Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Color(0xFF080D14),
        ),
        child: const Icon(Icons.smart_toy, color: Color(0xFF22D3EE)),
      ),
    );
  }
}
