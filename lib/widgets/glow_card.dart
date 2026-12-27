import 'package:flutter/material.dart';

class GlowCard extends StatelessWidget {
  const GlowCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? const Color(0x4422D3EE) : const Color(0xFFCBD5E1),
        ),
        boxShadow: dark
            ? [BoxShadow(color: const Color(0xFF22D3EE).withValues(alpha: .05), blurRadius: 16)]
            : null,
      ),
      child: child,
    );
  }
}
