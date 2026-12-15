import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/storage/secure_store.dart';

/// Read once in `main()` so the splash can route without waiting.
final onboardedInitialProvider = Provider<bool>((ref) => false);

class OnboardingController extends Notifier<bool> {
  @override
  bool build() => ref.watch(onboardedInitialProvider);

  Future<void> complete() async {
    await ref.read(secureStoreProvider).setFlag(SecureStore.kOnboarded, true);
    state = true;
  }
}

final onboardedProvider = NotifierProvider<OnboardingController, bool>(OnboardingController.new);
