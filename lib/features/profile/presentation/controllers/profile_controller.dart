import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/profile/data/profile_local_datasource.dart';
import 'package:expense_tracker/features/profile/domain/user_profile.dart';

final profileDataSourceProvider = Provider<ProfileLocalDataSource>(
  (ref) => ProfileLocalDataSource(ref.watch(appPrefsProvider).box),
);

/// State is null until the user has saved a profile (e.g. skipped setup).
class ProfileController extends Notifier<UserProfile?> {
  @override
  UserProfile? build() {
    final profile = ref.read(profileDataSourceProvider).read();
    CurrencyFormatter.defaultCode = profile?.currencyCode ?? 'USD';
    return profile;
  }

  Future<void> save(UserProfile profile) async {
    final ds = ref.read(profileDataSourceProvider);
    final oldAvatar = state?.avatarPath;
    if (oldAvatar != null && oldAvatar != profile.avatarPath) {
      await ds.deleteAvatar(oldAvatar);
    }
    await ds.write(profile);
    CurrencyFormatter.defaultCode = profile.currencyCode;
    state = profile;
  }

  Future<void> clear() async {
    final ds = ref.read(profileDataSourceProvider);
    await ds.deleteAvatar(state?.avatarPath);
    await ds.clear();
    CurrencyFormatter.defaultCode = 'USD';
    state = null;
  }
}

final profileControllerProvider =
    NotifierProvider<ProfileController, UserProfile?>(ProfileController.new);
