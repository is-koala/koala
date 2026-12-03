import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kayıt türü seçimi. Seçim cihazda tutuluyor; kayıt formu ve sonraki
/// adımlar hangi tarafın açılacağını buradan okuyor.
class RegisterTypeViewModel extends ChangeNotifier {
  Future<void> select({required bool isBusiness}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isBusiness', isBusiness);
  }
}
