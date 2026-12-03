import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:koala/employee/features/home/presentation/providers/page_provider.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/employee/features/settings/presentation/providers/identity_review_provider.dart';
import 'package:koala/product/network/session_manager.dart';
import 'package:koala/product/providers/notification_provider.dart';
import 'package:koala/product/services/firebase_messaging_push_token_source.dart';
import 'package:koala/product/services/maps_availability.dart';
import 'package:koala/product/services/push_messaging.dart';
import 'package:koala/product/services/push_token_lifecycle.dart';

/// Uygulamanın tek başlatma noktası; `main` senkron kalsın diye oturum burada
/// okunur. Yönlendirmeyi router muhafızı yapar, ekran yalnız bekler.
class SplashViewModel extends ChangeNotifier {
  SplashViewModel({
    required this._maps,
    required this._pages,
    required this._identityReview,
    required this._notifications,
    required this._users,
  });

  final MapsAvailability _maps;
  final PageProvider _pages;
  final IdentityReviewProvider _identityReview;
  final NotificationProvider _notifications;
  final UserProvider _users;
  bool _disposed = false;

  Future<void> initialize() async {
    // Harita bayrağı oturumdan **önce**: muhafız kullanıcıyı hemen haritaya
    // yollar, cevabın gelmiş olması gerek (#172).
    await _maps.resolve();
    if (_disposed) return;
    if (!_maps.isAvailable) _pages.setExploreViewToList();

    final session = SessionManager();
    await session.load();
    if (_disposed) return;
    if (session.isLoggedIn) {
      // Profil rozeti ve kimlik ekranı bekletmesin diye arkada; açılışı
      // geciktirmemek için beklenmiyor.
      unawaited(_identityReview.load(silent: true));
    }
    await PushMessaging.ensureInitialized();
    final pushTokens = PushTokenLifecycle();
    if (PushMessaging.isReady) {
      pushTokens.useSource(FirebaseMessagingPushTokenSource());
    }
    pushTokens.listen();
    await pushTokens.syncQuietly();
    if (_disposed) return;
    await PushMessaging.bindListeners(
      notifications: _notifications,
      users: _users,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
