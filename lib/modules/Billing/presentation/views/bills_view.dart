import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../../core/widgets/scaffold_style.dart';
import '../../data/models/billing_models.dart';
import '../../data/repos/billing_repo.dart';
import '../widgets/billing_widgets.dart';
import 'bill_page.dart';

/// Accounting → Bills: every appointment bill, with the same filter's totals
/// (billed, discounts, collected, refunded, outstanding) on top. Opens on today.
class BillsView extends StatefulWidget {
  const BillsView({super.key});

  @override
  State<BillsView> createState() => _BillsViewState();
}

class _BillsViewState extends State<BillsView> {
  final _repo = BillingRepo();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  DateTimeRange _range = DateTimeRange(start: DateTime.now(), end: DateTime.now());
  String? _paymentStatus;

  final List<BillListItem> _bills = [];
  BillsSummary _summary = BillsSummary();
  int _page = 1;
  int _totalPages = 1;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  static final _date = DateFormat('d MMM, h:mm a');
  static final _day = DateFormat('d MMM yyyy');

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _loadMore();
    });
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
      _page = 1;
    });
    try {
      final result = await _repo.listBills(
        page: 1,
        search: _search.text.trim(),
        paymentStatus: _paymentStatus,
        from: _range.start,
        to: _range.end,
      );
      _bills
        ..clear()
        ..addAll(result.bills);
      _summary = result.summary;
      _totalPages = result.totalPages;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _page >= _totalPages) return;
    setState(() => _loadingMore = true);
    try {
      final result = await _repo.listBills(
        page: _page + 1,
        search: _search.text.trim(),
        paymentStatus: _paymentStatus,
        from: _range.start,
        to: _range.end,
      );
      _page += 1;
      _bills.addAll(result.bills);
    } catch (_) {}
    if (mounted) setState(() => _loadingMore = false);
  }

  Future<void> _pickRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDateRange: _range,
    );
    if (picked == null) return;
    _range = picked;
    _reload();
  }

  Widget _tile(String label, String value, {Color? color}) {
    final theme = Theme.of(context);
    return Container(
      width: 150,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
          const SizedBox(height: 4),
          Text(value, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: color)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rangeLabel = _day.format(_range.start) == _day.format(_range.end)
        ? _day.format(_range.start)
        : '${_day.format(_range.start)} – ${_day.format(_range.end)}';

    return CustomScaffold(
      title: 'Bills',
      body: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            SizedBox(
              height: 72,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _tile('Billed (${_summary.count})', formatMoney(_summary.billed)),
                  _tile('Collected', formatMoney(_summary.collected),
                      color: Colors.green.shade600),
                  _tile('Outstanding', formatMoney(_summary.outstanding),
                      color: _summary.outstanding > 0 ? Colors.orange.shade800 : null),
                  _tile('Discounts', formatMoney(_summary.discounts)),
                  _tile('Refunded', formatMoney(_summary.refunded)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _reload(),
              decoration: InputDecoration(
                hintText: 'Patient name, file no., or bill no.',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.date_range, size: 18),
                  label: Text(rangeLabel),
                  onPressed: _pickRange,
                ),
                ...['unpaid', 'partial', 'paid', 'overpaid'].map((status) => FilterChip(
                      label: Text(paymentStatusLabels[status]!),
                      selected: _paymentStatus == status,
                      onSelected: (selected) {
                        _paymentStatus = selected ? status : null;
                        _reload();
                      },
                    )),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(padding: const EdgeInsets.all(24), child: Text(_error!))
            else if (_bills.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text('No bills for these filters.',
                      style: TextStyle(color: theme.hintColor)),
                ),
              )
            else
              ..._bills.map((bill) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      onTap: canViewBills()
                          ? () async {
                              final changed =
                                  await Get.to<bool>(() => BillPage(billId: bill.id));
                              if (changed == true) _reload();
                            }
                          : null,
                      title: Text(bill.patientName ?? 'Patient',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text([
                            bill.billNumber,
                            if (bill.appointmentDate != null) _date.format(bill.appointmentDate!),
                            if (bill.branchName != null) bill.branchName!,
                          ].join(' · ')),
                          const SizedBox(height: 4),
                          PaymentBadge(billing: bill.summary),
                        ],
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatMoney(bill.total, freeForZero: true),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          if (bill.discountTotal > 0)
                            Text('−${formatMoney(bill.discountTotal)}',
                                style: theme.textTheme.bodySmall),
                        ],
                      ),
                    ),
                  )),
            if (_loadingMore)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}
