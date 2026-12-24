import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/network/api_client.dart';
import '../../../models/shop_summary_model.dart';
import '../providers/summary_provider.dart';

/// Every shop month (11th to 10th) with money in, money spent and what
/// is left, plus the final amount for all months together.
class SummaryScreen extends ConsumerStatefulWidget {
  const SummaryScreen({super.key});

  @override
  ConsumerState<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends ConsumerState<SummaryScreen> {
  static final _money = NumberFormat.decimalPattern('en_IN');

  static const _inColor = Color(0xFFE65100);
  static const _spentColor = Color(0xFFC62828);
  static const _plusColor = Color(0xFF2E7D32);

  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(summaryProvider.notifier).load());
  }

  /// Saves Summary, Sales and Expenses sheets as one Excel file in
  /// Downloads (same way as the Excel Reports screen).
  Future<void> _exportExcel() async {
    setState(() => _exporting = true);
    try {
      final response = await ApiClient().exportShopRecords();
      final bytes = response.data as List<int>;

      Directory dir;
      if (Platform.isAndroid) {
        dir = Directory('/storage/emulated/0/Download');
        if (!await dir.exists()) {
          dir = await getApplicationDocumentsDirectory();
        }
      } else {
        dir = await getApplicationDocumentsDirectory();
      }

      final stamp = DateFormat('yyyy-MM-dd_HHmm').format(DateTime.now());
      final filename = 'SRMobiles_Shop_Records_$stamp.xlsx';
      final filePath = '${dir.path}/$filename';
      await File(filePath).writeAsBytes(bytes, flush: true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Saved to Downloads/$filename'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 6),
            action: SnackBarAction(
              label: 'OPEN',
              textColor: Colors.white,
              onPressed: () => OpenFile.open(filePath),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Export failed. Check the internet and try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _rs(double value) {
    final sign = value < 0 ? '-' : '';
    final abs = value.abs();
    if (abs.roundToDouble() == abs) {
      return '$sign₹${_money.format(abs.round())}';
    }
    return '$sign₹${_money.format(abs)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(summaryProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notifier = ref.read(summaryProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shop Summary'),
        actions: [
          IconButton(
            tooltip: 'Export to Excel',
            icon: _exporting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.file_download),
            onPressed: _exporting ? null : _exportExcel,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: notifier.load,
          ),
        ],
      ),
      body: state.isLoading && state.months.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : state.error != null && state.months.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          size: 48, color: Colors.red),
                      const SizedBox(height: 12),
                      Text(state.error!),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: notifier.load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: notifier.load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      _finalCard(state.overall),
                      const SizedBox(height: 12),
                      _overallBreakdown(state.overall, isDark),
                      const SizedBox(height: 20),
                      Text(
                        'Month by month',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color:
                              isDark ? Colors.white : Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (state.months.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: Text(
                            'Nothing entered yet. Add days in the Sales Book and payments in Expenses.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey.shade500),
                          ),
                        )
                      else
                        ...state.months.map((m) => _monthCard(m, isDark)),
                    ],
                  ),
                ),
    );
  }

  // ── FINAL AMOUNT ─────────────────────────────────────────────
  Widget _finalCard(SummaryOverall o) {
    final positive = o.finalAmount >= 0;
    final colors = positive
        ? const [Color(0xFF2E7D32), Color(0xFF66BB6A)]
        : const [Color(0xFFC62828), Color(0xFFEF5350)];
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Final amount',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              _rs(o.finalAmount),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 30,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Sales + PhonePe + Profit − all expenses · '
            '${o.salesMonths} months of sales',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _overallBreakdown(SummaryOverall o, bool isDark) {
    Widget line(String label, double value, {Color? color, bool bold = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontWeight:
                          bold ? FontWeight.bold : FontWeight.normal)),
            ),
            Text(
              _rs(value),
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E2E) : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          line('Total sales', o.sales),
          line('Total PhonePe', o.phonepe),
          line('Total profit', o.profit),
          const Divider(),
          line('Sales + PhonePe + Profit', o.total,
              color: _inColor, bold: true),
          line('Total spent', o.spent, color: _spentColor, bold: true),
        ],
      ),
    );
  }

  // ── ONE MONTH ────────────────────────────────────────────────
  Widget _monthCard(SummaryMonth m, bool isDark) {
    Widget figure(String label, double value, Color color) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _rs(value),
                style: TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 14, color: color),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(m.label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
              ),
              Text('${m.days} days · ${m.expenseCount} payments',
                  style:
                      TextStyle(fontSize: 11, color: Colors.grey.shade500)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              figure('In (S+P+P)', m.total, _inColor),
              figure('Spent', m.spent, _spentColor),
              figure('Left', m.net, m.net >= 0 ? _plusColor : _spentColor),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Sales ${_rs(m.sales)} · PhonePe ${_rs(m.phonepe)} · Profit ${_rs(m.profit)}',
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }
}
