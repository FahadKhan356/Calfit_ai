import 'package:flutter/material.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../models/coach_response.dart';

/// Progress bars block: rounded athletic bars with condensed scoreboard values.
class ProgressBarsBlock extends StatelessWidget {
  const ProgressBarsBlock({super.key, required this.block});

  final CoachBlock block;

  Color _resolveColor(String name) {
    switch (name.toLowerCase()) {
      case 'protein':
        return CF.protein;
      case 'carbs':
        return CF.carbs;
      case 'fat':
        return CF.fat;
      case 'water':
        return CF.water;
      case 'calories':
      default:
        return CF.volt;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final items = block.items.whereType<CoachProgressBarItem>().toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(CF.rTile),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (block.title.isNotEmpty) ...[
            Text(
              block.title.toUpperCase(),
              style: CFType.label(color: c.textMuted, size: 10.5),
            ),
            const SizedBox(height: 10),
          ],
          for (int i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      items[i].label,
                      style: CFType.title(
                        12.5,
                        color: c.text,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '${items[i].value.toInt()}',
                          style: CFType.number(15, color: c.text),
                        ),
                        Text(
                          ' / ${items[i].target.toInt()} ${items[i].unit}',
                          style: CFType.body(11.5, color: c.textMuted),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                CFBar(
                  value: items[i].target > 0
                      ? (items[i].value / items[i].target).clamp(0.0, 1.0)
                      : 0.0,
                  color: _resolveColor(items[i].color),
                  height: 7,
                  trackColor: c.track,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
