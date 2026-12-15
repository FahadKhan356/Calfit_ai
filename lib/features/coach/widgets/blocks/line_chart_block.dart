import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/cf_tokens.dart';
import '../../models/coach_response.dart';

/// Interactive 160px LineChart block with dashed target line and smooth curve.
class LineChartBlock extends StatelessWidget {
  const LineChartBlock({super.key, required this.block});

  final CoachBlock block;

  @override
  Widget build(BuildContext context) {
    final c = context.cf;
    final xLabels = block.x;
    final yValues = block.y;
    final double target = block.target > 0 ? block.target : 2.5;

    double maxY = target * 1.2;
    for (final v in yValues) {
      if (v > maxY) maxY = v * 1.2;
    }
    if (maxY <= 0) maxY = 5.0;

    final spots = <FlSpot>[];
    for (int i = 0; i < yValues.length; i++) {
      spots.add(FlSpot(i.toDouble(), yValues[i]));
    }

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
                  'TARGET $target ${block.unit.toUpperCase()}',
                  style: CFType.number(14, color: CF.water),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                maxY: maxY,
                minY: 0,
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => c.isDark ? CF.chalk : CF.ink,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        final index = spot.x.toInt();
                        final label =
                            index < xLabels.length ? xLabels[index] : '';
                        return LineTooltipItem(
                          '$label: ${spot.y.toStringAsFixed(1)} ${block.unit}',
                          CFType.title(
                            11,
                            color: c.isDark ? CF.ink : CF.chalk,
                            weight: FontWeight.w700,
                          ),
                        );
                      }).toList();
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
                  horizontalInterval: target > 0 ? target : 1.0,
                  getDrawingHorizontalLine: (value) {
                    if ((value - target).abs() < (target * 0.15)) {
                      return const FlLine(
                        color: CF.water,
                        strokeWidth: 1.2,
                        dashArray: [4, 4],
                      );
                    }
                    return FlLine(
                      color: c.border,
                      strokeWidth: 0.8,
                    );
                  },
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.35,
                    color: CF.water,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, barData, index) =>
                          FlDotCirclePainter(
                        radius: 3.5,
                        color: CF.water,
                        strokeWidth: 1.5,
                        strokeColor: c.surface,
                      ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          CF.water.withValues(alpha: 0.24),
                          CF.water.withValues(alpha: 0.0),
                        ],
                      ),
                    ),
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
