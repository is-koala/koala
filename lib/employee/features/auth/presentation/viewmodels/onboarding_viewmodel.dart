import 'package:flutter/foundation.dart';
import 'package:koala/product/network/session_manager.dart';

/// Tanıtım akışı. Sayfa konumu görünümün `PageController`'ında; burada yalnız
/// akışın görüldüğünün kaydı.
class OnboardingViewModel extends ChangeNotifier {
  OnboardingViewModel({SessionManager? session})
    : _session = session ?? SessionManager();

  final SessionManager _session;

  /// Bir daha gösterilmesin; muhafız bu bayrağa bakıyor.
  Future<void> finish() => _session.markOnboardingSeen();
}
