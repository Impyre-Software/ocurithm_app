import 'package:flutter/material.dart';

import '../../../core/utils/capability_keys.dart';
import '../../../core/utils/capability_services.dart';
import '../../../core/utils/snackbar_service.dart';
import '../../../core/widgets/scaffold_style.dart';
import '../data/finance_models.dart';
import '../data/finance_repo.dart';
import 'finance_widgets.dart';

/// Configuration → Expense categories (cycle 4 item 10): rent, salaries,
/// transportation… each one-time or recurring. Changed by expense approvers.
class ExpenseCategoriesView extends StatefulWidget {
  const ExpenseCategoriesView({super.key});

  @override
  State<ExpenseCategoriesView> createState() => _ExpenseCategoriesViewState();
}

class _ExpenseCategoriesViewState extends State<ExpenseCategoriesView> {
  late Future<List<ExpenseCategory>> _future = FinanceRepo().expenseCategories();

  bool get _canManage => CapabilityServices.hasCapability(CapabilityKeys.approveExpenses);

  void _reload() => setState(() => _future = FinanceRepo().expenseCategories());

  Future<void> _edit([ExpenseCategory? category]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _CategoryForm(category: category),
    );
    if (saved == true) _reload();
  }

  Future<void> _delete(ExpenseCategory category) async {
    final ok = await confirmAction(context,
        title: 'Delete ${category.name}?',
        message: 'A category with expenses cannot be deleted; make it inactive instead.');
    if (!ok) return;
    try {
      await FinanceRepo().deleteExpenseCategory(category.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Category deleted');
      _reload();
    } catch (e) {
      if (mounted) SnackbarService.showError(context, message: errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScaffold(
      title: 'Expense Categories',
      actions: [
        if (_canManage)
          IconButton(tooltip: 'Add category', icon: const Icon(Icons.add), onPressed: () => _edit()),
      ],
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<List<ExpenseCategory>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) return ListView(children: [ListMessage(errorText(snapshot.error!))]);
            final categories = snapshot.data!;
            if (categories.isEmpty) {
              return ListView(children: const [
                ListMessage('No categories yet. Add rent, salaries, transportation…'),
              ]);
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final type in const ['recurring', 'oneTime']) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 4),
                    child: Text(expenseTypeLabels[type]!, style: theme.textTheme.titleSmall),
                  ),
                  ...categories.where((c) => c.type == type).map((category) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          onTap: _canManage ? () => _edit(category) : null,
                          title: Text(category.name),
                          subtitle: category.description == null || category.description!.isEmpty
                              ? null
                              : Text(category.description!),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!category.isActive)
                                Text('Inactive', style: TextStyle(color: theme.hintColor)),
                              if (_canManage)
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () => _delete(category),
                                ),
                            ],
                          ),
                        ),
                      )),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CategoryForm extends StatefulWidget {
  const _CategoryForm({this.category});

  final ExpenseCategory? category;

  @override
  State<_CategoryForm> createState() => _CategoryFormState();
}

class _CategoryFormState extends State<_CategoryForm> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late final _description = TextEditingController(text: widget.category?.description ?? '');
  late String _type = widget.category?.type ?? 'recurring';
  late bool _isActive = widget.category?.isActive ?? true;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await FinanceRepo().saveExpenseCategory({
        'name': _name.text.trim(),
        'type': _type,
        'description': _description.text.trim(),
        'isActive': _isActive,
      }, id: widget.category?.id);
      if (!mounted) return;
      SnackbarService.showSuccess(context, message: 'Category saved');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      SnackbarService.showError(context, message: errorText(e));
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(widget.category == null ? 'New category' : 'Edit category',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Name', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'recurring', child: Text('Recurring (rent, salaries)')),
                DropdownMenuItem(value: 'oneTime', child: Text('One-time (repairs, transport)')),
              ],
              onChanged: (value) => setState(() => _type = value ?? 'recurring'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              decoration:
                  const InputDecoration(labelText: 'Description (optional)', border: OutlineInputBorder()),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              value: _isActive,
              onChanged: (value) => setState(() => _isActive = value),
            ),
            FilledButton(
              onPressed: _name.text.trim().length >= 2 && !_saving ? _save : null,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
