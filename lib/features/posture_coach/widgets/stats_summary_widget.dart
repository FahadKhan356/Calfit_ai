import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';

class StatsSummaryWidget extends StatelessWidget {
  final String timerDisplay;
  final int repCount;
  final int completedSets;
  final VoidCallback onDone;

  const StatsSummaryWidget({
    super.key,
    required this.timerDisplay,
    required this.repCount,
    required this.completedSets,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.cf;

    return Container(
      padding: const EdgeInsets.fromLTRB(CF.pagePad, 4, CF.pagePad, 32),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: c.border),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CFSheetHandle(),
          const SizedBox(height: 8),
          Container(
            width: 58,
            height: 58,
            decoration: const BoxDecoration(
              color: CF.volt,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: CF.onVolt,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'SESSION COMPLETE',
            style: CFType.display(28, color: c.text),
          ),
          const SizedBox(height: 4),
          Text(
            'Great workout form and discipline kept today.',
            style: CFType.body(13, color: c.textMuted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 22),
          CFCard(
            color: c.surfaceAlt,
            borderColor: c.border,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Expanded(
                  child: CFStat(
                    value: timerDisplay,
                    label: 'Duration',
                    size: 28,
                    crossAxisAlignment: CrossAxisAlignment.center,
                  ),
                ),
                Container(
                  width: 1,
                  height: 38,
                  color: c.border,
                ),
                Expanded(
                  child: CFStat(
                    value: '$repCount',
                    label: 'Reps Done',
                    color: c.accentText,
                    size: 28,
                    crossAxisAlignment: CrossAxisAlignment.center,
                  ),
                ),
                Container(
                  width: 1,
                  height: 38,
                  color: c.border,
                ),
                Expanded(
                  child: CFStat(
                    value: '$completedSets',
                    label: 'Sets Done',
                    size: 28,
                    crossAxisAlignment: CrossAxisAlignment.center,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          CFButton(
            label: 'Done',
            onPressed: onDone,
          ),
        ],
      ),
    );
  }
}
