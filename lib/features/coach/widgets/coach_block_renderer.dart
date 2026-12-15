import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../models/coach_response.dart';
import 'blocks/bar_chart_block.dart';
import 'blocks/line_chart_block.dart';
import 'blocks/progress_bars_block.dart';
import 'blocks/ring_block.dart';

/// Renders structured coach blocks safely with 10 px vertical spacing.
class CoachBlockRenderer extends StatelessWidget {
  const CoachBlockRenderer({super.key, required this.blocks});

  final List<CoachBlock> blocks;

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty) return const SizedBox.shrink();

    final List<Widget> children = [];

    for (int i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      Widget? rendered;

      switch (block.type) {
        case 'progress_bars':
          rendered = ProgressBarsBlock(block: block);
          break;
        case 'bar_chart':
          rendered = BarChartBlock(block: block);
          break;
        case 'line_chart':
          rendered = LineChartBlock(block: block);
          break;
        case 'ring':
          rendered = RingBlock(block: block);
          break;
        case 'stat_row':
          rendered = _buildStatRow(context, block);
          break;
        default:
          rendered = null; // Unknown types ignored safely
      }

      if (rendered != null) {
        if (children.isNotEmpty) {
          children.add(const SizedBox(height: 10));
        }
        children.add(rendered);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget _buildStatRow(BuildContext context, CoachBlock block) {
    final c = context.cf;
    final items = block.items.whereType<CoachStatRowItem>().toList();
    if (items.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        for (int i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.borderSubtle),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    items[i].label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CFType.label(color: c.textMuted, size: 9.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    items[i].value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CFType.number(18, color: c.text),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
