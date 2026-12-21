import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../services/expiry_service.dart';

/// Small coloured pill showing the expiration status.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});

  final ExpiryStatus status;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.of(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppColors.icon(status), size: 15, color: color),
          const SizedBox(width: 5),
          Text(
            AppColors.label(status),
            style: TextStyle(
              color: color,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
