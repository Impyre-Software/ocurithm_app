import 'package:flutter_test/flutter_test.dart';
import 'package:ocurithm/modules/Finance/data/finance_models.dart';

/// The booking preview must match the API's `computeSourceSplit` (cycle 4 item 11).
void main() {
  test('source collects, 20% + 14% VAT exclusive on 300', () {
    final split = SourceSplit.compute(
      shareMethod: 'percentage',
      shareValue: 20,
      vatRate: 14,
      vatMode: 'exclusive',
      sourceCollects: true,
      net: 300,
    );
    expect(split.share, 60);
    expect(split.vat, 8.4);
    expect(split.splitBase, 231.6);
    expect(split.dueFromSource, 231.6);
    expect(split.owedToSource, 0);
  });

  test('clinic collects, VAT inclusive: the clinic owes share + VAT', () {
    final split = SourceSplit.compute(
      shareMethod: 'fixed',
      shareValue: 114,
      vatRate: 14,
      vatMode: 'inclusive',
      sourceCollects: false,
      net: 300,
    );
    expect(split.vat, 14);
    expect(split.share, 100);
    expect(split.owedToSource, 114);
    expect(split.splitBase, 186);
  });

  test('never takes more than the net', () {
    final split = SourceSplit.compute(
      shareMethod: 'percentage',
      shareValue: 100,
      vatRate: 14,
      vatMode: 'exclusive',
      sourceCollects: false,
      net: 200,
    );
    expect(split.take, 200);
    expect(split.splitBase, 0);
  });
}
