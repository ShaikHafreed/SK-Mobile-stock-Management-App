double _d(dynamic v) => (v as num?)?.toDouble() ?? 0;

/// One shop month (11th to 10th) in the summary.
class SummaryMonth {
  final DateTime start;
  final String label;
  final double sales;
  final double phonepe;
  final double profit;
  final double total;
  final double spent;
  final double net;
  final int days;
  final int expenseCount;

  SummaryMonth({
    required this.start,
    required this.label,
    required this.sales,
    required this.phonepe,
    required this.profit,
    required this.total,
    required this.spent,
    required this.net,
    required this.days,
    required this.expenseCount,
  });

  factory SummaryMonth.fromJson(Map<String, dynamic> json) {
    return SummaryMonth(
      start: DateTime.parse(json['start'] as String),
      label: json['label'] as String? ?? '',
      sales: _d(json['sales']),
      phonepe: _d(json['phonepe']),
      profit: _d(json['profit']),
      total: _d(json['total']),
      spent: _d(json['spent']),
      net: _d(json['net']),
      days: (json['days'] as num?)?.toInt() ?? 0,
      expenseCount: (json['expense_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// All months together. finalAmount = Sales + PhonePe + Profit - Spent.
class SummaryOverall {
  final int months;
  final int salesMonths;
  final double sales;
  final double phonepe;
  final double profit;
  final double total;
  final double spent;
  final double finalAmount;

  const SummaryOverall({
    this.months = 0,
    this.salesMonths = 0,
    this.sales = 0,
    this.phonepe = 0,
    this.profit = 0,
    this.total = 0,
    this.spent = 0,
    this.finalAmount = 0,
  });

  factory SummaryOverall.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SummaryOverall();
    return SummaryOverall(
      months: (json['months'] as num?)?.toInt() ?? 0,
      salesMonths: (json['sales_months'] as num?)?.toInt() ?? 0,
      sales: _d(json['sales']),
      phonepe: _d(json['phonepe']),
      profit: _d(json['profit']),
      total: _d(json['total']),
      spent: _d(json['spent']),
      finalAmount: _d(json['final_amount']),
    );
  }
}
