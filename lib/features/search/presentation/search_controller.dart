import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../domain/search_repository.dart';

class SearchState {
  const SearchState({
    this.text = '',
    this.results,
    this.loading = false,
    this.errorMessage,
  });

  final String text;
  final SearchResults? results;
  final bool loading;
  final String? errorMessage;

  bool get hasQuery => text.trim().isNotEmpty;

  SearchState copyWith({
    String? text,
    SearchResults? results,
    bool? loading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SearchState(
      text: text ?? this.text,
      results: results ?? this.results,
      loading: loading ?? this.loading,
      errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}

/// Búsqueda local con debounce, cancelación de peticiones obsoletas y
/// registro del historial en SQLite.
class SearchController extends Notifier<SearchState> {
  Timer? _debounce;
  int _requestId = 0;

  @override
  SearchState build() {
    ref.onDispose(() => _debounce?.cancel());
    return const SearchState();
  }

  void onQueryChanged(String raw) {
    _debounce?.cancel();
    if (raw.trim().isEmpty) {
      _requestId++;
      state = SearchState(text: raw);
      return;
    }
    state = state.copyWith(text: raw, loading: true, clearError: true);
    _debounce = Timer(
      const Duration(milliseconds: AppConstants.searchDebounceMs),
      () => searchNow(raw),
    );
  }

  Future<void> searchNow(String raw) async {
    _debounce?.cancel();
    final query = raw.trim();
    if (query.isEmpty) {
      _requestId++;
      state = SearchState(text: raw);
      return;
    }
    final requestId = ++_requestId;
    state = state.copyWith(text: raw, loading: true, clearError: true);
    final repository = ref.read(searchRepositoryProvider);
    try {
      final results = await repository.search(query);
      if (requestId != _requestId) return;
      state = state.copyWith(text: raw, results: results, loading: false);
      await repository.saveSearch(query);
    } catch (_) {
      if (requestId != _requestId) return;
      state = state.copyWith(
        text: raw,
        loading: false,
        errorMessage: 'No se pudo completar la búsqueda.',
      );
    }
  }

  void reset() {
    _debounce?.cancel();
    _requestId++;
    state = const SearchState();
  }
}

final searchControllerProvider =
    NotifierProvider<SearchController, SearchState>(SearchController.new);

final searchHistoryProvider = StreamProvider<List<SearchHistoryEntry>>((ref) {
  return ref.watch(searchRepositoryProvider).watchRecentSearches();
});
