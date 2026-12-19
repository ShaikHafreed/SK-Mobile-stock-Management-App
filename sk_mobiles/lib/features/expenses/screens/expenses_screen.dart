import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/expense_model.dart';
import '../providers/expenses_provider.dart';

class _Category {
  final String key;
  final String label;
  final IconData icon;
  final Color color;

  const _Category(this.key, this.label, this.icon, this.color);
}

/// Must match EXPENSE_CATEGORIES in backend/app/models/expense.py.
const _categories = [
  _Category('rent', 'Shop rent', Icons.store, Color(0xFF6A1B9A)),
  _Category('current_bill', 'Current bill', Icons.bolt, Color(0xFFF57F17)),
  _Category('act_bill', 'ACT bill', Icons.wifi, Color(0xFF00838F)),
  _Category('stock', 'Stock purchase', Icons.inventory_2, Color(0xFF1565C0)),
  _Category(
      'accessories', 'Accessories', Icons.headphones, Color(0xFF2E7D32)),
  _Category('other', 'Other', Icons.receipt_long, Color(0xFF546E7A)),
];

_Category _categoryFor(String key) => _categories.firstWhere(
      (c) => c.key == key,
      orElse: () => _categories.last,
    );

/// Shop expenses and purchases: rent, bills and stock buys,
/// with Spent per shop month (11th to 10th of the next month).
class ExpensesScreen extends ConsumerStatefulWidget {
  const ExpensesScreen({super.key});

  @override
  ConsumerState<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends ConsumerState<ExpensesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static final _money = NumberFormat.decimalPattern('en_IN');
  static final _dayFormat = DateFormat('dd MMM, EEE');
  static final _fullDate = DateFormat('dd MMM yyyy');

  static const _spentColor = Color(0xFFC62828);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    Future.microtask(
        () => ref.read(expensesProvider.notifier).load(DateTime.now()));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _rs(double value) {
    if (value.roundToDouble() == value) {
      return '₹${_money.format(value.round())}';
    }
    return '₹${_money.format(value)}';
  }

  double _parse(String text) =>
      double.tryParse(text.replaceAll(',', '').trim()) ?? 0;

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? AppTheme.error : AppTheme.success,
    ));
  }

  // ── ADD / EDIT AN EXPENSE ────────────────────────────────────
  void _openExpenseSheet({ExpenseModel? expense}) {
    final isEdit = expense != null;
    DateTime pickedDate = expense?.date ?? DateTime.now();
    String category = expense?.category ?? 'stock';
    final descCtrl = TextEditingController(text: expense?.description ?? '');
    final amountCtrl = TextEditingController(
      text: expense == null
          ? ''
          : (expense.amount.roundToDouble() == expense.amount
              ? expense.amount.round().toString()
              : expense.amount.toString()),
    );
    final notesCtrl = TextEditingController(text: expense?.notes ?? '');
    final suggestions = ref.read(expensesProvider).suggestions;
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isEdit ? 'Edit Expense' : 'Add Expense',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  // ── DATE ─────────────────────────
                  Material(
                    color: Colors.transparent,
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Colors.grey.shade400),
                      ),
                      leading: const Icon(Icons.calendar_today,
                          color: AppTheme.primary),
                      title: Text(_fullDate.format(pickedDate)),
                      subtitle: const Text('Tap to change date'),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: pickedDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now()
                              .add(const Duration(days: 1)),
                        );
                        if (picked != null) {
                          setSheetState(() => pickedDate = picked);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  // ── CATEGORY ─────────────────────
                  const Text('Type',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: _categories
                        .map((c) => ChoiceChip(
                              avatar: Icon(c.icon,
                                  size: 16,
                                  color: category == c.key
                                      ? Colors.white
                                      : c.color),
                              label: Text(c.label),
                              selected: category == c.key,
                              selectedColor: c.color,
                              labelStyle: TextStyle(
                                color: category == c.key
                                    ? Colors.white
                                    : null,
                              ),
                              onSelected: (_) =>
                                  setSheetState(() => category = c.key),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  // ── DESCRIPTION ──────────────────
                  TextField(
                    controller: descCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Paid to / what for',
                      hintText: 'e.g. supplier name, shop rent',
                      prefixIcon: Icon(Icons.edit_note),
                    ),
                  ),
                  if (suggestions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: suggestions
                          .map((s) => ActionChip(
                                label: Text(s.description,
                                    style: const TextStyle(fontSize: 12)),
                                onPressed: () => setSheetState(() {
                                  descCtrl.text = s.description;
                                  category = s.category;
                                }),
                              ))
                          .toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // ── AMOUNT ───────────────────────
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      prefixText: '₹ ',
                      prefixIcon:
                          Icon(Icons.currency_rupee, color: _spentColor),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      prefixIcon: Icon(Icons.notes),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    icon: saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save),
                    label:
                        Text(isEdit ? 'Save Changes' : 'Save Expense'),
                    onPressed: saving
                        ? null
                        : () async {
                            final description = descCtrl.text.trim();
                            final amount = _parse(amountCtrl.text);
                            if (description.isEmpty) {
                              _showMessage('Enter who it was paid to',
                                  isError: true);
                              return;
                            }
                            if (amount <= 0) {
                              _showMessage('Enter an amount above 0',
                                  isError: true);
                              return;
                            }
                            setSheetState(() => saving = true);
                            final error = await ref
                                .read(expensesProvider.notifier)
                                .saveExpense(
                                  id: expense?.id,
                                  date: pickedDate,
                                  category: category,
                                  description: description,
                                  amount: amount,
                                  notes: notesCtrl.text.trim(),
                                );
                            if (error != null) {
                              setSheetState(() => saving = false);
                              _showMessage(error, isError: true);
                              return;
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            _tabController.animateTo(0);
                            _showMessage(isEdit
                                ? 'Expense updated'
                                : 'Expense saved');
                          },
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline,
                          color: AppTheme.error),
                      label: const Text('Delete this expense',
                          style: TextStyle(color: AppTheme.error)),
                      onPressed: () async {
                        final toDelete = expense!;
                        final confirmed = await _confirmDelete(toDelete);
                        if (!confirmed) return;
                        final error = await ref
                            .read(expensesProvider.notifier)
                            .deleteExpense(toDelete.id);
                        if (error != null) {
                          _showMessage(error, isError: true);
                          return;
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        _showMessage('Expense deleted');
                      },
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<bool> _confirmDelete(ExpenseModel expense) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this expense?'),
        content: Text(
            '${expense.description}, ${_rs(expense.amount)} on ${_fullDate.format(expense.date)} will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: AppTheme.error)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // ── BUILD ────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(expensesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Expenses'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(expensesProvider.notifier).load(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: 'Month'),
            Tab(text: 'All Months'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openExpenseSheet(),
        backgroundColor: _spentColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Expense'),
      ),
      body: state.isLoading && state.period == null
          ? const Center(child: CircularProgressIndicator())
          : state.error != null && state.period == null
              ? _buildError(state.error!)
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildMonthTab(state, isDark),
                    _buildAllMonthsTab(state, isDark),
                  ],
                ),
    );
  }

  Widget _buildError(String message) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 48, color: Colors.red),
          const SizedBox(height: 12),
          Text(message),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () => ref.read(expensesProvider.notifier).load(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text, bool isDark) => Text(
        text,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white : Colors.grey.shade800,
        ),
      );

  Widget _spentCard(String title, double spent, int count, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: const Border(left: BorderSide(color: _spentColor, width: 4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _rs(spent),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: _spentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Text('$count entries',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
        ],
      ),
    );
  }

  Widget _categoryBreakdown(List<CategoryTotal> totals, bool isDark) {
    if (totals.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: totals.map((t) {
          final c = _categoryFor(t.category);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(c.icon, size: 18, color: c.color),
                const SizedBox(width: 10),
                Expanded(child: Text(t.label)),
                Text(_rs(t.amount),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── MONTH TAB ────────────────────────────────────────────────
  Widget _buildMonthTab(ExpensesState state, bool isDark) {
    final period = state.period;
    if (period == null) return const SizedBox.shrink();
    final notifier = ref.read(expensesProvider.notifier);

    return RefreshIndicator(
      onRefresh: () => notifier.load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // ── MONTH SWITCHER ─────────────────
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFC62828), Color(0xFFEF5350)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left, color: Colors.white),
                  onPressed:
                      state.isLoading ? null : notifier.showPrevious,
                ),
                Expanded(
                  child: Text(
                    period.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
                IconButton(
                  icon:
                      const Icon(Icons.chevron_right, color: Colors.white),
                  onPressed: state.isLoading ? null : notifier.showNext,
                ),
              ],
            ),
          ),
          if (state.isLoading)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          const SizedBox(height: 14),
          _spentCard('Spent this month', period.spent, period.count, isDark),
          _categoryBreakdown(period.byCategory, isDark),
          const SizedBox(height: 20),
          _sectionTitle('Entries', isDark),
          const SizedBox(height: 10),
          if (period.entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.receipt_long,
                      size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text(
                    'No expenses for this month yet.\nTap Add Expense to start.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ],
              ),
            )
          else
            ...period.entries.map((e) => _buildExpenseRow(e, isDark)),
        ],
      ),
    );
  }

  Widget _buildExpenseRow(ExpenseModel e, bool isDark) {
    final c = _categoryFor(e.category);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          onTap: () => _openExpenseSheet(expense: e),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: c.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(c.icon, color: c.color, size: 20),
          ),
          title: Text(e.description,
              style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(
            '${_dayFormat.format(e.date)} · ${e.categoryLabel}'
            '${e.notes != null && e.notes!.isNotEmpty ? '\n${e.notes}' : ''}',
            style: const TextStyle(fontSize: 12),
          ),
          trailing: Text(
            _rs(e.amount),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 15,
              color: _spentColor,
            ),
          ),
        ),
      ),
    );
  }

  // ── ALL MONTHS TAB ───────────────────────────────────────────
  Widget _buildAllMonthsTab(ExpensesState state, bool isDark) {
    final notifier = ref.read(expensesProvider.notifier);

    return RefreshIndicator(
      onRefresh: () => notifier.load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _sectionTitle('All months (${state.periods.length})', isDark),
          const SizedBox(height: 10),
          _spentCard(
              'Total spent', state.grandSpent, state.grandCount, isDark),
          _categoryBreakdown(state.grandByCategory, isDark),
          const SizedBox(height: 16),
          if (state.periods.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                'No expenses entered yet.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade500),
              ),
            )
          else
            ...state.periods.map((p) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      title: Text(p.label,
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${p.count} entries',
                          style: const TextStyle(fontSize: 11)),
                      trailing: Text(
                        _rs(p.spent),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _spentColor,
                        ),
                      ),
                      onTap: () {
                        notifier.load(p.start);
                        _tabController.animateTo(0);
                      },
                    ),
                  ),
                )),
        ],
      ),
    );
  }
}
