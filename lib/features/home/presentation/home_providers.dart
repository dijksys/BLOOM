import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_providers.dart';
import '../../../core/constants/app_constants.dart';
import '../domain/home_repository.dart';

final homeOverviewProvider = StreamProvider<HomeOverview>((ref) {
  return ref.watch(homeRepositoryProvider).watchOverview();
});

final topPlayedProvider = StreamProvider<List<TopItem>>((ref) {
  return ref
      .watch(homeRepositoryProvider)
      .watchTopPlayed(limit: AppConstants.topPlayedLimit);
});

final homeSongsProvider = StreamProvider((ref) {
  return ref
      .watch(musicLibraryRepositoryProvider)
      .watchAvailableSongsLimited(AppConstants.homeSongsLimit);
});
