import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .24),
      child: Image.asset(
        'assets/expiryguard_logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
      ),
    );
  }
}

class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: -1, end: 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 1050),
      curve: Curves.easeOutCubic,
      builder: (context, shine, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (bounds) => LinearGradient(
          colors: const [AppColors.brand, AppColors.goldLight, AppColors.brand],
          begin: Alignment(shine - 1, -1),
          end: Alignment(shine + 1, 1),
        ).createShader(bounds),
        child: child,
      ),
      child: Text(
        S.appName,
        textDirection: TextDirection.ltr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: Colors.white,
          fontSize: size,
          fontWeight: FontWeight.w700,
          letterSpacing: .2,
          height: 1.2,
        ),
      ),
    );
  }
}

/// Beveled icon tile with a directional highlight and a raised edge.
class GoldIcon extends StatelessWidget {
  const GoldIcon(this.icon, {super.key, this.size = 42, this.selected = false});

  final IconData icon;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * .27),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: selected
              ? const [AppColors.goldLight, AppColors.brand, AppColors.goldDark]
              : const [Color(0xFF47341E), AppColors.surface, AppColors.ink],
        ),
        border: Border.all(
          color: selected ? AppColors.goldLight : AppColors.line,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x77000000),
            blurRadius: 7,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Icon(
        icon,
        size: size * .55,
        color: selected ? AppColors.ink : AppColors.goldLight,
      ),
    );
  }
}
