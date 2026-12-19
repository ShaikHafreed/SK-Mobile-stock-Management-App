import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/network/api_client.dart';
import '../../../models/expense_model.dart';

class ExpensesState {
  final bool isLoading;
  final ExpensePeriodModel? period;
  final List<ExpensePeriodModel> periods;
  final double grandSpent;
  final int grandCount;
  final List<CategoryTotal> grandByCategory;
  final List<ExpenseSuggestion> suggestions;
  final String? error;

  ExpensesState({
    this.isLoading = false,
    this.period,
    this.periods = const [],
    this.grandSpent = 0,
    this.grandCount = 0,
    this.grandByCategory = const [],
    this.suggestions = const [],
    this.error,
  });

  ExpensesState copyWith({
    bool? isLoading,
    ExpensePeriodModel? period,
    List<ExpensePeriodModel>? periods,
    double? grandSpent,
    int? grandCount,
    List<CategoryTotal>? grandByCategory,
    List<ExpenseSuggestion>? suggestions,
    String? error,
  }) {
    return ExpensesState(
      isLoading: isLoading ?? this.isLoading,
      period: period ?? this.period,
      periods: periods ?? this.periods,
      grandSpent: grandSpent ?? this.grandSpent,
      grandCount: grandCount ?? this.grandCount,
      grandByCategory: grandByCategory ?? this.grandByCategory,
      suggestions: suggestions ?? this.suggestions,
      error: error,
    );
  }
}

class ExpensesNotifier extends StateNotifier<ExpensesState> {
  ExpensesNotifier() : super(ExpensesState());

  static final _apiDate = DateFormat('yyyy-MM-dd');

  DateTime _shown = DateTime.now();

  /// Loads the shop month (11th to 10th) that contains [day], every
  /// month's Spent, and recent descriptions for quick fill.
  Future<void> load([DateTime? day]) async {
    if (day != null) _shown = day;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final results = await Future.wait([
        ApiClient().getExpensePeriod(_apiDate.format(_shown)),
        ApiClient().getExpensePeriods(),
        ApiClient().getExpenseDescriptions(),
      ]);
      final periodData = results[0].data;
      final listData = results[1].data;
      final descData = results[2].data;
      final grand =
          (listData['grand_spent'] as Map<String, dynamic>?) ?? {};
      state = state.copyWith(
        isLoading: false,
        period: ExpensePeriodModel.fromJson(
            periodData['period'] as Map<String, dynamic>),
        periods: ((listData['periods'] as List?) ?? [])
            .map((p) =>
                ExpensePeriodModel.fromJson(p as Map<String, dynamic>))
            .toList(),
        grandSpent: (grand['amount'] as num?)?.toDouble() ?? 0,
        grandCount: (grand['count'] as num?)?.toInt() ?? 0,
        grandByCategory: CategoryTotal.listFrom(listData['by_category']),
        suggestions: ((descData['descriptions'] as List?) ?? [])
            .map((d) =>
                ExpenseSuggestion.fromJson(d as Map<String, dynamic>))
            .toList(),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load expenses',
      );
    }
  }

  Future<void> showPrevious() async {
    final prev = state.period?.previous;
    if (prev != null) await load(prev);
  }

  Future<void> showNext() async {
    final next = state.period?.next;
    if (next != null) await load(next);
  }

  String _errorFrom(Object e, String fallback) {
    if (e is DioException) {
      final body = e.response?.data;
      if (body is Map && body['error'] != null) {
        return body['error'].toString();
      }
    }
    return fallback;
  }

  /// Returns null on success, or an error message to show.
  Future<String?> saveExpense({
    int? id,
    required DateTime date,
    required String category,
    required String description,
    required double amount,
    String notes = '',
  }) async {
    final data = {
      'date': _apiDate.format(date),
      'category': category,
      'description': description,
      'amount': amount,
      'notes': notes,
    };
    try {
      if (id == null) {
        await ApiClient().addExpense(data);
      } else {
        await ApiClient().updateExpense(id, data);
      }
      await load(date);
      return null;
    } catch (e) {
      return _errorFrom(
          e, 'Could not save. Check the internet and try again.');
    }
  }

  Future<String?> deleteExpense(int id) async {
    try {
      await ApiClient().deleteExpense(id);
      await load();
      return null;
    } catch (e) {
      return _errorFrom(e, 'Could not delete. Please try again.');
    }
  }
}

final expensesProvider = StateNotifierProvider<ExpensesNotifier, ExpensesState>((ref) => ExpensesNotifier());
