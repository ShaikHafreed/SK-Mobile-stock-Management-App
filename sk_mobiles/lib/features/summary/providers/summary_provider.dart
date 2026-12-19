import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../models/shop_summary_model.dart';

class SummaryState {
  final bool isLoading;
  final List<SummaryMonth> months;
  final SummaryOverall overall;
  final String? error;

  SummaryState({
    this.isLoading = false,
    this.months = const [],
    this.overall = const SummaryOverall(),
    this.error,
  });

  SummaryState copyWith({
    bool? isLoading,
    List<SummaryMonth>? months,
    SummaryOverall? overall,
    String? error,
  }) {
    return SummaryState(
      isLoading: isLoading ?? this.isLoading,
      months: months ?? this.months,
      overall: overall ?? this.overall,
      error: error,
    );
  }
}

class SummaryNotifier extends StateNotifier<SummaryState> {
  SummaryNotifier() : super(SummaryState());

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final response = await ApiClient().getShopSummary();
      final data = response.data;
      state = state.copyWith(
        isLoading: false,
        months: ((data['months'] as List?) ?? [])
            .map((m) => SummaryMonth.fromJson(m as Map<String, dynamic>))
            .toList(),
        overall: SummaryOverall.fromJson(
            data['overall'] as Map<String, dynamic>?),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load summary',
      );
    }
  }
}

final summaryProvider = StateNotifierProvider<SummaryNotifier, SummaryState>((ref) => SummaryNotifier());
