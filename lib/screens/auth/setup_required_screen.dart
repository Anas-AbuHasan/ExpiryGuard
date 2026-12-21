import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import 'auth_frame.dart';

/// Shown instead of the app when Firebase has not been configured yet.
class SetupRequiredScreen extends StatelessWidget {
  const SetupRequiredScreen({super.key, this.details});

  final String? details;

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.settings_suggest_outlined, size: 44),
          const SizedBox(height: 12),
          Text(
            S.setupTitle,
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          const Text(S.setupBody, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const SelectableText(
              S.setupCommand,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontFamily: 'monospace',
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(S.setupGuide, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
