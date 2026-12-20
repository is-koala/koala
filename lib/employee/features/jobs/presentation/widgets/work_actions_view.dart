import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/chat/models/messaging_availability.dart';
import 'package:koala/employee/features/jobs/models/cancellation.dart';
import 'package:koala/employee/features/jobs/models/my_job.dart';
import 'package:koala/employee/features/jobs/models/timesheet_event.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/work_actions.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/dispute/dispute_routes.dart';
import 'package:koala/product/formatters/turkish_money_formatter.dart';
import 'package:koala/product/models/report.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/reason_dialog.dart';
import 'package:koala/product/widgets/report_sheet.dart';

/// [WorkActions]'ın ekran tarafı: onay ve gerekçe diyalogları, toast'lar ve
/// yönlendirmeler. İşlerim ve iş detayı aynı metinleri göstersin diye ortak.
mixin WorkActionsView<T extends StatefulWidget> on State<T> {
  static const double _dialogLineHeight = 1.4;

  WorkActions get workActions;

  int _seenTimesheetDeliveries = 0;

  /// Mesai kuyruğuna bağlanır; ilk kareden sonra çağrılır. Bağlanmadan önce
  /// teslim edilmiş kayıt da bir kez söylenir.
  Future<void> startWorkActions() async {
    workActions.addListener(_onWorkActionsChanged);
    final started = await workActions.startTimesheetQueue();
    if (!mounted) return;
    if (!started) AppToast.error(context, 'Mesai kuyruğu başlatılamadı.');
    _onWorkActionsChanged();
  }

  void stopWorkActions() {
    workActions.removeListener(_onWorkActionsChanged);
  }

  void _onWorkActionsChanged() {
    final deliveries = workActions.timesheetDeliveries;
    if (deliveries == _seenTimesheetDeliveries || !mounted) return;
    _seenTimesheetDeliveries = deliveries;
    AppToast.success(context, 'Mesai kaydı gönderildi.');
  }

  void _toast<R>(Result<R> result, {required String Function(R) success}) {
    if (!mounted) return;
    switch (result) {
      case Ok(:final value):
        AppToast.success(context, success(value));
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  /// Kapı kapalıysa işveren tarafının değil çalışanın cümlesi gösterilir.
  Future<void> openChat(MyJob job) async {
    final result = await workActions.openChat(job);
    if (result == null || !mounted) return;
    switch (result) {
      case Ok(:final value):
        await context.push('/chat-detail', extra: value);
      case Failure(:final error):
        final gate = MessagingAvailability.fromErrorCode(error.errorCode);
        AppToast.error(
          context,
          gate?.noteFor(asEmployer: false) ?? error.message,
        );
    }
  }

  /// Sunucu gerekçe istemiyor, o yüzden [ConfirmDialog]. Başarıda `true`.
  Future<bool> withdrawApplication(MyJob job) async {
    if (workActions.withdrawing) return false;

    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Başvurunuzu geri çekin',
      message:
          '"${job.title}" ilanına yaptığınız başvuru geri çekilecek ve '
          'işveren artık yanıtlayamayacak. İlan hâlâ açıksa yeniden '
          'başvurabilirsiniz.',
      actionLabel: 'Geri Çek',
    );
    if (confirmed != true || !mounted) return false;

    final result = await workActions.withdraw(job);
    if (result == null) return false;
    _toast(result, success: (_) => 'Başvurunuz geri çekildi');
    return result is Ok;
  }

  /// Kesinti tahmin ettirilmiyor, sunucuya soruluyor.
  Future<void> cancelAssignment(MyJob job) async {
    final previewResult = await workActions.previewCancellation(job);
    if (previewResult == null || !mounted) return;
    final CancellationPreview? preview;
    switch (previewResult) {
      case Ok(:final value):
        preview = value;
      case Failure(:final error):
        AppToast.error(context, error.message);
        return;
    }

    final reason = await ReasonDialog.show(
      context,
      title: 'İşi iptal et',
      description: _cancellationDescription(job, preview),
      fieldLabel: 'İptal gerekçeniz',
      confirmLabel: 'İptal Et',
    );
    if (reason == null || !mounted) return;

    final result = await workActions.cancel(job, reason);
    if (result != null) _toast(result, success: (message) => message);
  }

  /// Önizleme geldiyse tutar, gelmediyse kural; her durumda tutarın bağlayıcı
  /// olmadığı söylenir.
  String _cancellationDescription(MyJob job, CancellationPreview? preview) {
    final opening =
        '"${job.title}" işi iptal edilecek ve geri alınamayacak. '
        'Sık iptal profilinizi etkileyebilir.';

    if (preview == null) {
      return '$opening\n\nSizin iptalinizde kesinti uygulanmıyor, ücret '
          'işverene iade ediliyor.';
    }

    if (!preview.hasFee) {
      return '$opening\n\nBu iptalde sizden kesinti yapılmayacak.';
    }

    return '$opening\n\nBu iptalde %${preview.feePercent} kesinti '
        'uygulanacak (${TurkishMoneyFormatter.format(preview.feeAmount, 'TRY')}). Tutar iptal '
        'anında yeniden hesaplanır.';
  }

  /// Yalnız para emanetteyken. "Ödemen hızlanır" diye sunulmamalı: ödeme
  /// durur.
  Future<void> openDispute(MyJob job) async {
    final reason = await ReasonDialog.show(
      context,
      title: 'Sorun bildir',
      description:
          '"${job.title}" işiyle ilgili bir sorun bildireceksiniz. '
          'Emanetteki ücret, Koala konuyu inceleyip sonuçlandırana kadar '
          'dondurulur — yani ödeme hızlanmaz, durur.',
      fieldLabel: 'Yaşadığınız sorun',
      confirmLabel: 'Bildir',
      isDestructive: false,
    );
    if (reason == null || !mounted) return;

    final result = await workActions.openDispute(job, reason);
    if (result == null) return;
    _toast(result, success: (message) => message);

    // Açılınca doğrudan kanıt ekleme (#215); kapanınca satır yeniden okunur.
    final assignmentId = job.assignmentId;
    if (result is Ok && assignmentId != null && mounted) {
      await context.push(DisputeRoutes.location(assignmentId));
      if (mounted) await workActions.refreshWork();
    }
  }

  Future<void> checkIn(MyJob job) async =>
      _announceTimesheet(job, await workActions.checkIn(job));

  Future<void> checkOut(MyJob job) async =>
      _announceTimesheet(job, await workActions.checkOut(job));

  void _announceTimesheet(MyJob job, TimesheetSubmission? submission) {
    if (!mounted) return;
    switch (submission) {
      case TimesheetSubmission.sent:
        break;
      case TimesheetSubmission.pending:
        AppToast.info(context, 'Kaydedildi, gönderilmeyi bekliyor.');
      case TimesheetSubmission.requiresSupport:
        AppToast.error(
          context,
          'Mesai kaydı için destek gerekiyor.',
          actionLabel: 'Destek Al',
          onAction: () => openTimesheetSupport(job),
        );
      case null:
        AppToast.error(
          context,
          'Mesai kaydı cihazda saklanamadı. Tekrar deneyin.',
        );
    }
  }

  Future<void> openTimesheetSupport(MyJob job) async {
    final jobId = job.jobId;
    if (jobId == null) {
      await context.push('/reports');
      return;
    }
    await ReportSheet.show(
      context,
      ReportTarget.job(jobId: jobId, title: job.title),
    );
  }

  Future<void> respondToAssignment(MyJob job, {required bool accepted}) async {
    final result = await workActions.respond(job, accepted: accepted);
    if (result != null) _toast(result, success: (message) => message);
  }

  /// Geri alınamaz: atama kapanır, iş başkasına gider.
  Future<void> confirmReject(MyJob job) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.secondaryCircular,
        ),
        title: Text('İşi reddet', style: dialogContext.textTheme.titleMedium),
        content: Text(
          '"${job.title}" işini reddederseniz bu iş size kapanır ve geri '
          'alamazsınız. İşveren başka birini seçebilir.',
          style: dialogContext.textTheme.bodyMedium?.copyWith(
            color: dialogContext.textSecondary,
            height: _dialogLineHeight,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Reddet'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    await respondToAssignment(job, accepted: false);
  }
}
