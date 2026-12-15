import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/session.dart';
import 'network/api_client.dart';
import 'permissions/access.dart';
import 'storage/secure_store.dart';

/// Overridden in `main()` once the cookie jar is ready.
final secureStoreProvider = Provider<SecureStore>((ref) => throw UnimplementedError('secureStoreProvider is overridden in main()'));
final apiClientProvider = Provider<ApiClient>((ref) => throw UnimplementedError('apiClientProvider is overridden in main()'));

/// What the signed-in user may see.
final accessProvider = Provider<Access>((ref) => ref.watch(meProvider)?.access ?? Access.empty);
