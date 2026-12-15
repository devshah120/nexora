import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/providers.dart';
import 'core/storage/secure_store.dart';
import 'features/onboarding/onboarding_state.dart';
import 'core/theme/tokens.dart';
import 'shared/forms/form_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.dark, systemNavigationBarColor: AppColors.canvas, systemNavigationBarIconBrightness: Brightness.dark));

  final store = SecureStore();
  // The server is fixed at build time (--dart-define=NEXORA_API_URL); drop any
  // address an earlier build let the user save.
  await store.delete(SecureStore.kServerUrl);
  const serverUrl = AppConfig.defaultApiUrl;
  final jar = PersistCookieJar(storage: SecureCookieStorage(store));

  // Signed in without "Keep me signed in": the session ends when the app
  // process does, like a browser-session cookie on the web.
  if (await store.flag(SecureStore.kSessionOnly)) {
    await jar.deleteAll();
    await store.setFlag(SecureStore.kSessionOnly, false);
  }

  final api = ApiClient(baseUrl: serverUrl, cookieJar: jar);
  final onboarded = await store.flag(SecureStore.kOnboarded);
  await FormCatalog.load();

  runApp(ProviderScope(
    // Failed requests are retried by the user (pull to refresh / Try again),
    // never silently in a loop against a server that said no.
    retry: (_, _) => null,
    overrides: [
      secureStoreProvider.overrideWithValue(store),
      apiClientProvider.overrideWithValue(api),
      onboardedInitialProvider.overrideWithValue(onboarded),
    ],
    child: const NexoraApp(),
  ));
}
