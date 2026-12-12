import 'package:flutter/material.dart';

import '../../data/models/billing_models.dart';

/// One figure with its label and an optional explanation under it.
class MoneyTile extends StatelessWidget {
  const MoneyTile(
      {super.key, required this.label, required this.value, this.hint, this.color});

  final String label;
  final String value;
  final String? hint;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(color: theme.hintColor);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: muted),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: color)),
          if (hint != null) ...[const SizedBox(height: 2), Text(hint!, style: muted)],
        ],
      ),
    );
  }
}

/// Two tiles per row, each row as tall as its taller tile.
class TileGrid extends StatelessWidget {
  const TileGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          for (var i = 0; i < children.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: children[i]),
                    const SizedBox(width: 8),
                    Expanded(
                        child: i + 1 < children.length
                            ? children[i + 1]
                            : const SizedBox.shrink()),
                  ],
                ),
              ),
            ),
        ],
      );
}

/// Billed, collected, refunded and net collected: the Bills page and the
/// Accounting Dashboard show the same four (cycle 7 items 4 and 13).
class IncomeTiles extends StatelessWidget {
  const IncomeTiles({super.key, required this.totals});
  final BillsSummary totals;

  @override
  Widget build(BuildContext context) => TileGrid(
        children: [
          MoneyTile(
            label: 'Billed (${totals.count} bills)',
            value: formatMoney(totals.billed),
            hint: 'After ${formatMoney(totals.discounts)} in discounts',
          ),
          MoneyTile(
              label: 'Collected',
              value: formatMoney(totals.collected),
              color: Colors.green.shade600),
          MoneyTile(
            label: 'Refunded',
            value: formatMoney(totals.refunded),
            hint: 'Includes discounts given after payment',
          ),
          MoneyTile(
            label: 'Net collected',
            value: formatMoney(totals.collected - totals.refunded),
            hint: '${formatMoney(totals.outstanding)} still outstanding',
          ),
        ],
      );
}
