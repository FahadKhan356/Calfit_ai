import 'package:flutter/material.dart';

import '../../../core/theme/cf_tokens.dart';
import '../../../shared/widgets/cf_widgets.dart';

/// Horizontal athletic prompt pills shown above the input bar.
/// Offers quick insight queries: "Today's balance", "Macro gaps", "Hydration", "Weekly trend".
class QuickChips extends StatelessWidget {
  const QuickChips({
    super.key,
    required this.onSelect,
    this.isBusy = false,
  });

  final ValueChanged<String> onSelect;
  final bool isBusy;

  static const List<_QuickChipItem> _items = [
    _QuickChipItem(
      label: "Today's balance",
      icon: Icons.bolt_rounded,
      query: "How's my calorie balance today?",
    ),
    _QuickChipItem(
      label: 'Macro gaps',
      icon: Icons.pie_chart_outline_rounded,
      query: 'What are my macro gaps today?',
    ),
    _QuickChipItem(
      label: 'Hydration',
      icon: Icons.water_drop_rounded,
      query: 'How is my hydration status today?',
    ),
    _QuickChipItem(
      label: 'Weekly trend',
      icon: Icons.trending_up_rounded,
      query: 'Show my weekly calorie and nutrition trend',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: CF.pagePad),
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = _items[index];
          return _buildChip(context, item);
        },
      ),
    );
  }

  Widget _buildChip(BuildContext context, _QuickChipItem item) {
    final c = context.cf;
    final chip = AnimatedOpacity(
      duration: const Duration(milliseconds: 160),
      opacity: isBusy ? 0.5 : 1.0,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(CF.rPill),
          border: Border.all(color: c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              item.icon,
              size: 15,
              color: c.accentText,
            ),
            const SizedBox(width: 6),
            Text(
              item.label,
              style: CFType.title(
                12.5,
                color: c.text,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );

    if (isBusy) return chip;
    return CFPressable(
      onTap: () => onSelect(item.query),
      child: chip,
    );
  }
}

class _QuickChipItem {
  const _QuickChipItem({
    required this.label,
    required this.icon,
    required this.query,
  });

  final String label;
  final IconData icon;
  final String query;
}
