import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/jobs/models/review.dart';
import 'package:koala/employee/features/jobs/presentation/providers/review_provider.dart';

/// Tamamlanmış işi değerlendirme. Gönderilen değerlendirme [ReviewProvider]'a
/// yazılır; İşlerim satırı "Değerlendirdiniz"i oradan okuyor.
class ReviewViewModel extends ChangeNotifier {
  ReviewViewModel({required this.subject, required this._reviews});

  final ReviewSubject subject;
  final ReviewProvider _reviews;

  static const int maxRating = 5;

  int _rating = 0;
  bool _isAnonymous = false;
  bool _isSubmitting = false;
  bool _disposed = false;

  int get rating => _rating;

  bool get isAnonymous => _isAnonymous;

  bool get isSubmitting => _isSubmitting;

  void setRating(int value) => _set(() => _rating = value);

  void setAnonymous(bool value) => _set(() => _isAnonymous = value);

  /// Başarıda `null`, değilse ekrana gösterilecek hata.
  Future<String?> submit(String comment) async {
    if (_rating == 0) return 'Lütfen bir puan verin';

    final assignmentId = subject.assignmentId;
    if (assignmentId == null) return 'Bu iş henüz değerlendirilemez';

    _set(() => _isSubmitting = true);
    final trimmed = comment.trim();
    final sent = await _reviews.submitReview(
      assignmentId: assignmentId,
      rating: _rating,
      comment: trimmed.isEmpty ? null : trimmed,
      anonymous: !subject.isEmployer && _isAnonymous,
    );
    _set(() => _isSubmitting = false);

    // `409` "zaten değerlendirilmiş" de buraya; sunucunun mesajı yeterli.
    if (!sent) return _reviews.errorMessage ?? 'Değerlendirme gönderilemedi';
    return null;
  }

  void _set(VoidCallback change) {
    if (_disposed) return;
    change();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
