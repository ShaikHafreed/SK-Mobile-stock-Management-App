import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/network/api_client.dart';
import '../../../models/daily_sale_model.dart';

class SalesState {
  final bool isLoading;
  final SalesPeriodModel? period;
  final List<SalesPeriodModel> periods;
  final SalesTotals grandTotals;
  final String? error;

  SalesState({
    this.isLoading = false,
    this.period,
    this.periods = const [],
    this.grandTotals = const SalesTotals(),
    this.error,
  });

  SalesState copyWith({
    bool? isLoading,
    SalesPeriodModel? period,
    List<SalesPeriodModel>? periods,
    SalesTotals? grandTotals,
    String? error,
  }) {
    return SalesState(
      isLoading: isLoading ?? this.isLoading,
      period: period ?? this.period,
      periods: periods ?? this.periods,
      grandTotals: grandTotals ?? this.grandTotals,
      error: error,
    );
  }
}

class SalesNotifier extends StateNotifier<SalesState> {
  SalesNotifier() : super(SalesState());

  static final _apiDate = DateFormat('yyyy-MM-dd');

  DateTime _shown = DateTime.now();

  /// Loads the shop month (11th to 10th) that contains [day],
  /// and the list of all months with their totals.
  Future<void> load([DateTime? day]) async {
    if (day != null) _shown = day;
    state = state.copyWith(isLoading: true, error: null);
    try {
      final results = await Future.wait([
        ApiClient().getSalesPeriod(_apiDate.format(_shown)),
        ApiClient().getSalesPeriods(),
      ]);
      final periodData = results[0].data;
      final listData = results[1].data;
      state = state.copyWith(
        isLoading: false,
        period: SalesPeriodModel.fromJson(
            periodData['period'] as Map<String, dynamic>),
        periods: ((listData['periods'] as List?) ?? [])
            .map((p) =>
                SalesPeriodModel.fromJson(p as Map<String, dynamic>))
            .toList(),
        grandTotals: SalesTotals.fromJson(
            listData['grand_totals'] as Map<String, dynamic>?),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load sales',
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

  /// Returns null on success, or an error message to show.
  Future<String?> saveDay({
    int? id,
    required DateTime date,
    required double sales,
    required double phonepe,
    required double profit,
    String notes = '',
  }) async {
    final data = {
      'date': _apiDate.format(date),
      'sales': sales,
      'phonepe': phonepe,
      'profit': profit,
      'notes': notes,
    };
    try {
      if (id == null) {
        await ApiClient().addSalesDay(data);
      } else {
        await ApiClient().updateSalesDay(id, data);
      }
      await load(date);
      return null;
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map && body['error'] != null) {
        return body['error'].toString();
      }
      return 'Could not save. Check the internet and try again.';
    } catch (e) {
      return 'Could not save. Please try again.';
    }
  }

  Future<String?> deleteDay(int id) async {
    try {
      await ApiClient().deleteSalesDay(id);
      await load();
      return null;
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map && body['error'] != null) {
        return body['error'].toString();
      }
      return 'Could not delete. Please try again.';
    } catch (e) {
      return 'Could not delete. Please try again.';
    }
  }
}

final salesProvider = StateNotifierProvider<SalesNotifier, SalesState>((ref) => SalesNotifier());
