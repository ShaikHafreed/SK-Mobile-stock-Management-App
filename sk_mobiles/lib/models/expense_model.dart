class ExpenseModel {
  final int id;
  final DateTime date;
  final String category;
  final String categoryLabel;
  final String description;
  final double amount;
  final String? notes;

  ExpenseModel({
    required this.id,
    required this.date,
    required this.category,
    required this.categoryLabel,
    required this.description,
    required this.amount,
    this.notes,
  });

  factory ExpenseModel.fromJson(Map<String, dynamic> json) {
    return ExpenseModel(
      id: json['id'] as int,
      date: DateTime.parse(json['date'] as String),
      category: json['category'] as String? ?? 'other',
      categoryLabel: json['category_label'] as String? ?? 'Other',
      description: json['description'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      notes: json['notes'] as String?,
    );
  }
}

class CategoryTotal {
  final String category;
  final String label;
  final double amount;

  CategoryTotal({
    required this.category,
    required this.label,
    required this.amount,
  });

  factory CategoryTotal.fromJson(Map<String, dynamic> json) {
    return CategoryTotal(
      category: json['category'] as String? ?? 'other',
      label: json['label'] as String? ?? 'Other',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
    );
  }

  static List<CategoryTotal> listFrom(dynamic list) =>
      ((list as List?) ?? [])
          .map((c) => CategoryTotal.fromJson(c as Map<String, dynamic>))
          .toList();
}

/// One shop month (11th to 10th) of expenses.
class ExpensePeriodModel {
  final DateTime start;
  final DateTime end;
  final String label;
  final double spent;
  final int count;
  final List<CategoryTotal> byCategory;
  final List<ExpenseModel> entries;
  final DateTime? previous;
  final DateTime? next;

  ExpensePeriodModel({
    required this.start,
    required this.end,
    required this.label,
    required this.spent,
    required this.count,
    this.byCategory = const [],
    this.entries = const [],
    this.previous,
    this.next,
  });

  factory ExpensePeriodModel.fromJson(Map<String, dynamic> json) {
    final spent = (json['spent'] as Map<String, dynamic>?) ?? {};
    return ExpensePeriodModel(
      start: DateTime.parse(json['start'] as String),
      end: DateTime.parse(json['end'] as String),
      label: json['label'] as String? ?? '',
      spent: (spent['amount'] as num?)?.toDouble() ?? 0,
      count: (spent['count'] as num?)?.toInt() ?? 0,
      byCategory: CategoryTotal.listFrom(json['by_category']),
      entries: ((json['entries'] as List?) ?? [])
          .map((e) => ExpenseModel.fromJson(e as Map<String, dynamic>))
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

/// A recent description with its category, for quick fill.
class ExpenseSuggestion {
  final String description;
  final String category;

  ExpenseSuggestion({required this.description, required this.category});

  factory ExpenseSuggestion.fromJson(Map<String, dynamic> json) {
    return ExpenseSuggestion(
      description: json['description'] as String? ?? '',
      category: json['category'] as String? ?? 'other',
    );
  }
}
