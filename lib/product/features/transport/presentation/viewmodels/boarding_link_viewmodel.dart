import 'package:material_ui/material_ui.dart';
import 'package:koala/product/features/transport/models/boarding.dart';
import 'package:koala/product/features/transport/presentation/widgets/boarding_result_panel.dart';

/// Oturumun tarafına göre rotada seçiliyor; tarafın tarama ekranıyla aynı
/// sonucu üretir.
typedef BoardingLinkSubmit = Future<BoardingResultPanel> Function(
  BoardingToken token,
  DateTime capturedAt,
);

/// Telefon kamerasıyla okutulan biniş bağlantısı (#217). Servis QR'ı işçinin,
/// çalışan QR'ı işverenin işi; yanlış tarafta gönderilmez, ne yapılacağı
/// söylenir. Bağlantı kendiliğinden gönderilmez: yanlışlıkla açılan bir
/// bağlantı biniş yazmasın diye kullanıcı onaylar, bir kez gönderilir.
class BoardingLinkViewModel extends ChangeNotifier {
  BoardingLinkViewModel({
    required String token,
    required BoardingTokenKind acceptedKind,
    required this._submit,
    DateTime Function()? now,
  }) : _capturedAt = (now ?? DateTime.now)().toUtc(),
       _acceptedKind = acceptedKind,
       _token = BoardingToken.fromValue(token) {
    final parsed = _token;
    if (parsed == null) {
      _result = const BoardingResultPanel(
        tone: BoardingResultTone.failure,
        message: invalidMessage,
      );
    } else if (parsed.kind != acceptedKind) {
      _result = BoardingResultPanel(
        tone: BoardingResultTone.failure,
        message: wrongSideMessage(acceptedKind),
      );
    }
  }

  static const String invalidMessage =
      'Bu biniş bağlantısı geçersiz. QR\'ı Koala uygulamasının içinden '
      'okutmayı deneyin.';

  static String wrongSideMessage(BoardingTokenKind accepted) =>
      accepted == BoardingTokenKind.shuttle
      ? 'Bu bir çalışan QR\'ı; işverenin okutması gerekiyor. Siz servisteki '
            'QR\'ı okutun.'
      : 'Bu bir servis QR\'ı; çalışanların okutması içindir. Çalışanın '
            'kişisel QR\'ını okutun.';

  final BoardingTokenKind _acceptedKind;
  final BoardingLinkSubmit _submit;
  final DateTime _capturedAt;
  final BoardingToken? _token;
  bool _sent = false;
  bool _disposed = false;

  BoardingResultPanel? _result;
  BoardingResultPanel? get result => _result;

  /// Bağlantı geçerli, kullanıcının onayı bekleniyor.
  bool get awaitingConfirmation => !_sent && _result == null;

  bool get isSending => _sent && _result == null;

  /// Onay ekranında ne kaydedileceği.
  String get confirmationMessage => _acceptedKind == BoardingTokenKind.shuttle
      ? 'Bu servise bindiğinizi kaydetmek üzeresiniz.'
      : 'Bu çalışanın servise bindiğini kaydetmek üzeresiniz.';

  /// Okuma anı bağlantının açılışı, onay anı değil.
  Future<void> send() async {
    final token = _token;
    if (_sent || _result != null || token == null) return;
    _sent = true;
    notifyListeners();

    final result = await _submit(token, _capturedAt);
    if (_disposed) return;
    _result = result;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
