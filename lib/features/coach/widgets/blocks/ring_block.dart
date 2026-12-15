import 'package:flutter/material.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../../../shared/widgets/cf_widgets.dart';
import '../../models/coach_response.dart';

/// Single circular progress ring block matching the athletic VOLT aesthetic.
class RingBlock extends StatelessWidget {
  const RingBlock({super.key, required this.block});

  final CoachBlock block;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final double target = block.target > 0 ? block.target : 2000;
    final double value = block.value;
    final double ratio = target > 0 ? (value / target).clamp(0.0, 1.0) : 0.0;
    final int percent = (ratio * 100).round();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: c.surfaceAlt,
        borderRadius: BorderRadius.circular(CF.rTile),
        border: Border.all(color: c.borderSubtle),
      ),
      child: Row(
        children: [
          CFRing(
            value: ratio,
            size: 56,
            stroke: 6,
            color: CF.volt,
            trackColor: c.track,
            child: Text(
              '$percent%',
              style: CFType.number(16, color: c.text),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (block.title.isNotEmpty ? block.title : 'Target progress')
                      .toUpperCase(),
                  style: CFType.label(color: c.textMuted, size: 10.5),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${value.toInt()}',
                      style: CFType.number(22, color: c.text),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '/ ${target.toInt()} ${block.unit}',
                      style: CFType.body(12.5, color: c.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
