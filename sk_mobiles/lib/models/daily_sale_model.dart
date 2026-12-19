class DailySaleModel {
  final int id;
  final DateTime date;
  final double sales;
  final double phonepe;
  final double profit;
  final double total;
  final String? notes;

  DailySaleModel({
    required this.id,
    required this.date,
    required this.sales,
    required this.phonepe,
    required this.profit,
    required this.total,
    this.notes,
  });

  factory DailySaleModel.fromJson(Map<String, dynamic> json) {
    return DailySaleModel(
      id: json['id'] as int,
      date: DateTime.parse(json['date'] as String),
      sales: (json['sales'] as num?)?.toDouble() ?? 0,
      phonepe: (json['phonepe'] as num?)?.toDouble() ?? 0,
      profit: (json['profit'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String?,
    );
  }
}

class SalesTotals {
  final double sales;
  final double phonepe;
  final double profit;
  final double total;
  final int days;

  const SalesTotals({
    this.sales = 0,
    this.phonepe = 0,
    this.profit = 0,
    this.total = 0,
    this.days = 0,
  });

  factory SalesTotals.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SalesTotals();
    return SalesTotals(
      sales: (json['sales'] as num?)?.toDouble() ?? 0,
      phonepe: (json['phonepe'] as num?)?.toDouble() ?? 0,
      profit: (json['profit'] as num?)?.toDouble() ?? 0,
      total: (json['total'] as num?)?.toDouble() ?? 0,
      days: (json['days'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One shop month: 11th of a month to the 10th of the next.
class SalesPeriodModel {
  final DateTime start;
  final DateTime end;
  final String label;
  final SalesTotals totals;
  final List<DailySaleModel> entries;
  final DateTime? previous;
  final DateTime? next;

  SalesPeriodModel({
    required this.start,
    required this.end,
    required this.label,
    required this.totals,
    this.entries = const [],
    this.previous,
    this.next,
  });

  factory SalesPeriodModel.fromJson(Map<String, dynamic> json) {
    return SalesPeriodModel(
      start: DateTime.parse(json['start'] as String),
      end: DateTime.parse(json['end'] as String),
      label: json['label'] as String? ?? '',
      totals: SalesTotals.fromJson(
          json['totals'] as Map<String, dynamic>?),
      entries: ((json['entries'] as List?) ?? [])
          .map((e) =>
              DailySaleModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      previous: json['previous'] != null
          ? DateTime.parse(json['previous'] as String)
          : null,
      next: json['next'] != null
          ? DateTime.parse(json['next'] as String)
          : null,
    );
  }
}
