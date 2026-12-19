import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/daily_sale_model.dart';
import '../providers/sales_provider.dart';

/// Daily sales book: sales, PhonePe and profit for each day,
/// totalled per shop month (11th to 10th of the next month).
class SalesScreen extends ConsumerStatefulWidget {
  const SalesScreen({super.key});

  @override
  ConsumerState<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends ConsumerState<SalesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  static final _money = NumberFormat.decimalPattern('en_IN');
  static final _dayFormat = DateFormat('dd MMM, EEE');
  static final _fullDate = DateFormat('dd MMM yyyy');

  static const _salesColor = Color(0xFF1565C0);
  static const _phonepeColor = Color(0xFF5F259F);
  static const _profitColor = Color(0xFF2E7D32);
  static const _totalColor = Color(0xFFE65100);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    Future.microtask(
        () => ref.read(salesProvider.notifier).load(DateTime.now()));
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _rs(double value) {
    final rounded = value.roundToDouble();
    if (rounded == value) return '₹${_money.format(value.round())}';
    return '₹${_money.format(value)}';
  }

  double _parse(String text) =>
      double.tryParse(text.replaceAll(',', '').trim()) ?? 0;

  String _fieldText(double value) {
    if (value == 0) return '';
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toString();
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: isError ? AppTheme.error : AppTheme.success,
    ));
  }

  // ── ADD / EDIT A DAY ─────────────────────────────────────────
  void _openDaySheet({DailySaleModel? entry}) {
    final isEdit = entry != null;
    DateTime pickedDate = entry?.date ?? DateTime.now();
    final salesCtrl =
        TextEditingController(text: _fieldText(entry?.sales ?? 0));
    final phonepeCtrl =
        TextEditingController(text: _fieldText(entry?.phonepe ?? 0));
    final profitCtrl =
        TextEditingController(text: _fieldText(entry?.profit ?? 0));
    final notesCtrl = TextEditingController(text: entry?.notes ?? '');
    bool saving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final total = _parse(salesCtrl.text) +
              _parse(phonepeCtrl.text) +
              _parse(profitCtrl.text);

          Widget amountField(
              TextEditingController ctrl, String label, Color color) {
            return TextField(
              controller: ctrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: (_) => setSheetState(() {}),
              decoration: InputDecoration(
                labelText: label,
                prefixText: '₹ ',
                prefixIcon:
                    Icon(Icons.currency_rupee, color: color, size: 20),
              ),
            );
          }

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
                    isEdit ? 'Edit Day' : 'Add Day',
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
                  amountField(salesCtrl, 'Sales', _salesColor),
                  const SizedBox(height: 12),
                  amountField(phonepeCtrl, 'PhonePe', _phonepeColor),
                  const SizedBox(height: 12),
                  amountField(profitCtrl, 'Profit', _profitColor),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                      prefixIcon: Icon(Icons.notes),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ── LIVE TOTAL ───────────────────
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _totalColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Text('Total (Sales + PhonePe + Profit)',
                            style: TextStyle(fontSize: 13)),
                        const Spacer(),
                        Text(
                          _rs(total),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: _totalColor,
                          ),
                        ),
                      ],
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
                    label: Text(isEdit ? 'Save Changes' : 'Save Day'),
                    onPressed: saving
                        ? null
                        : () async {
                            setSheetState(() => saving = true);
                            final error = await ref
                                .read(salesProvider.notifier)
                                .saveDay(
                                  id: entry?.id,
                                  date: pickedDate,
                                  sales: _parse(salesCtrl.text),
                                  phonepe: _parse(phonepeCtrl.text),
                                  profit: _parse(profitCtrl.text),
                                  notes: notesCtrl.text.trim(),
                                );
                            if (error != null) {
                              setSheetState(() => saving = false);
                              _showMessage(error, isError: true);
                              return;
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            _tabController.animateTo(0);
                            _showMessage(
                                isEdit ? 'Day updated' : 'Day saved');
                          },
                  ),
                  if (isEdit) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline,
                          color: AppTheme.error),
                      label: const Text('Delete this day',
                          style: TextStyle(color: AppTheme.error)),
                      onPressed: () async {
                        final toDelete = entry!;
                        final confirmed = await _confirmDelete(toDelete);
                        if (!confirmed) return;
                        final error = await ref
                            .read(salesProvider.notifier)
                            .deleteDay(toDelete.id);
                        if (error != null) {
                          _showMessage(error, isError: true);
                          return;
                        }
                        if (ctx.mounted) Navigator.pop(ctx);
                        _showMessage('Day deleted');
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

  Future<bool> _confirmDelete(DailySaleModel entry) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this day?'),
        content: Text(
            '${_fullDate.format(entry.date)} will be removed from the sales book.'),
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
    final state = ref.watch(salesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Book'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(salesProvider.notifier).load(),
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
        onPressed: () => _openDaySheet(),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add Day'),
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
            onPressed: () => ref.read(salesProvider.notifier).load(),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  // ── MONTH TAB ────────────────────────────────────────────────
  Widget _buildMonthTab(SalesState state, bool isDark) {
    final period = state.period;
    if (period == null) return const SizedBox.shrink();
    final notifier = ref.read(salesProvider.notifier);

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
                colors: [Color(0xFF1565C0), Color(0xFF42A5F5)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left,
                      color: Colors.white),
                  onPressed: state.isLoading ? null : notifier.showPrevious,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        period.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${period.totals.days} days entered',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right,
                      color: Colors.white),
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
          // ── TOTALS ─────────────────────────
          _buildTotalsGrid(period.totals, isDark),
          const SizedBox(height: 20),
          Text(
            'Daily entries',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 10),
          if (period.entries.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.menu_book,
                      size: 56, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text(
                    'No days entered for this month yet.\nTap Add Day to start.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                ],
              ),
            )
          else
            ...period.entries.map((e) => _buildDayRow(e, isDark)),
        ],
      ),
    );
  }

  Widget _buildTotalsGrid(SalesTotals totals, bool isDark) {
    Widget tile(String label, double value, Color color) {
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade500)),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _rs(value),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(children: [
          tile('Sales', totals.sales, _salesColor),
          const SizedBox(width: 10),
          tile('PhonePe', totals.phonepe, _phonepeColor),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          tile('Profit', totals.profit, _profitColor),
          const SizedBox(width: 10),
          tile('Total', totals.total, _totalColor),
        ]),
      ],
    );
  }

  Widget _buildDayRow(DailySaleModel e, bool isDark) {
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
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openDaySheet(entry: e),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _dayFormat.format(e.date),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 10,
                        children: [
                          Text('Sales ${_rs(e.sales)}',
                              style: const TextStyle(
                                  fontSize: 11, color: _salesColor)),
                          Text('PhonePe ${_rs(e.phonepe)}',
                              style: const TextStyle(
                                  fontSize: 11, color: _phonepeColor)),
                          Text('Profit ${_rs(e.profit)}',
                              style: const TextStyle(
                                  fontSize: 11, color: _profitColor)),
                        ],
                      ),
                      if (e.notes != null && e.notes!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(e.notes!,
                            style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500)),
                      ],
                    ],
                  ),
                ),
                Text(
                  _rs(e.total),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: _totalColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── ALL MONTHS TAB ───────────────────────────────────────────
  Widget _buildAllMonthsTab(SalesState state, bool isDark) {
    final notifier = ref.read(salesProvider.notifier);
    final grand = state.grandTotals;

    return RefreshIndicator(
      onRefresh: () => notifier.load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text(
            'All months (${state.periods.length})',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 10),
          _buildTotalsGrid(grand, isDark),
          const SizedBox(height: 16),
          if (state.periods.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                'No sales entered yet.',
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
                      subtitle: Text(
                        'Sales ${_rs(p.totals.sales)} · PhonePe ${_rs(p.totals.phonepe)} · Profit ${_rs(p.totals.profit)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: Text(
                        _rs(p.totals.total),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _totalColor,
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
