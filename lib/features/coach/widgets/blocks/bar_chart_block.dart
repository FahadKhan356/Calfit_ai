import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../models/coach_response.dart';

/// Interactive 160px BarChart block with dashed target line and rounded bars.
class BarChartBlock extends StatelessWidget {
  const BarChartBlock({super.key, required this.block});

  final CoachBlock block;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final xLabels = block.x;
    final yValues = block.y;
    final double target = block.target > 0 ? block.target : 2500;

    double maxY = target * 1.15;
    for (final v in yValues) {
      if (v > maxY) maxY = v * 1.15;
    }
    if (maxY <= 0) maxY = 100;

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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    block.title.toUpperCase(),
                    overflow: TextOverflow.ellipsis,
                    style: CFType.label(color: c.textMuted, size: 10.5),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'TARGET ${target.toInt()} ${block.unit.toUpperCase()}',
                  style: CFType.number(14, color: c.accentText),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 160,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                minY: 0,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => c.isDark ? CF.chalk : CF.ink,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final label =
                          groupIndex < xLabels.length ? xLabels[groupIndex] : '';
                      return BarTooltipItem(
                        '$label: ${rod.toY.toInt()} ${block.unit}',
                        CFType.title(
                          11,
                          color: c.isDark ? CF.ink : CF.chalk,
                          weight: FontWeight.w700,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final index = value.toInt();
                        if (index < 0 || index >= xLabels.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            xLabels[index].toUpperCase(),
                            style: CFType.label(
                              color: c.textMuted,
                              size: 9.5,
                              weight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: target > 0 ? target : 1000,
                  getDrawingHorizontalLine: (value) {
                    if ((value - target).abs() < (target * 0.1)) {
                      return FlLine(
                        color: c.accentText,
                        strokeWidth: 1.2,
                        dashArray: const [4, 4],
                      );
                    }
                    return FlLine(
                      color: c.border,
                      strokeWidth: 0.8,
                    );
                  },
                ),
                borderData: FlBorderData(show: false),
                barGroups: [
                  for (int i = 0; i < yValues.length; i++)
                    BarChartGroupData(
                      x: i,
                      showingTooltipIndicators:
                          (i >= yValues.length - 2 && yValues[i] > 0)
                              ? [0]
                              : [],
                      barRods: [
                        BarChartRodData(
                          toY: yValues[i],
                          color: CF.volt,
                          width: 14,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(6),
                          ),
                          backDrawRodData: BackgroundBarChartRodData(
                            show: true,
                            toY: maxY,
                            color: c.track,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
