import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/features/account/account_routes.dart';
import 'package:koala/product/models/user_session.dart';
import 'package:koala/product/features/account/presentation/viewmodels/sessions_viewmodel.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/session_device_icon.dart';
import 'package:koala/product/widgets/status_badge.dart';

/// Giriş yapılmış cihazlar listesi; `Scaffold` ve başlık çağırana ait.
class SessionView extends StatefulWidget {
  const SessionView({
    super.key,
    required this.viewModel,
    this.bottomPadding = AppSizes.space,
  });

  final SessionsViewModel viewModel;

  /// İşveren tarafında navbar'ın altında kalmasın diye büyütülüyor.
  final double bottomPadding;

  @override
  State<SessionView> createState() => _SessionViewState();
}

class _SessionViewState extends State<SessionView> {
  SessionsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  Future<void> _run(
    Future<Result<void>?> Function() call, {
    required String successMessage,
  }) async {
    final result = await call();
    if (result == null || !mounted) return;
    switch (result) {
      case Ok():
        AppToast.success(context, successMessage);
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  Future<void> _openDetail(UserSession session) async {
    final error = await _viewModel.openDetail(
      session,
      (detail) =>
          context.push<bool>(AccountRoutes.sessionDetail, extra: detail),
    );
    if (error != null && mounted) AppToast.error(context, error);
  }

  Future<void> _revoke(UserSession session) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Oturumu kapat',
      message:
          '"${session.displayName}" cihazındaki oturum kapatılacak. '
          'O cihaz yeniden giriş yapmak zorunda kalacak.',
      actionLabel: 'Kapat',
    );

    if (confirmed != true) return;

    await _run(
      () => _viewModel.revoke(session),
      successMessage: 'Oturum kapatıldı',
    );
  }

  Future<void> _revokeOthers() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Diğer cihazlardan çık',
      message:
          'Bu cihaz dışındaki bütün oturumlar kapatılacak. '
          'Kendi oturumunuz açık kalacak.',
      actionLabel: 'Hepsini Kapat',
    );

    if (confirmed != true) return;

    await _run(
      _viewModel.revokeOthers,
      successMessage: 'Diğer oturumlar kapatıldı',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Column(
        children: [
          ?_revokeOthersBar(),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget? _revokeOthersBar() {
    if (_viewModel.others.isEmpty) return null;

    return Align(
      alignment: Alignment.centerRight,
      child: Padding(
        padding: AppPadding.horizontalSmall,
        child: TextButton(
          onPressed: _viewModel.isWorking ? null : _revokeOthers,
          child: Text(
            'Diğer Cihazlardan Çık',
            style: context.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: AppColors.danger,
            ),
          ),
        ),
      ),
    );
  }

  Widget _body() {
    if (_viewModel.isLoading && _viewModel.sessions.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_viewModel.sessions.isEmpty && _viewModel.errorMessage != null) {
      return EmptyState(
        icon: AppIcons.alert,
        title: 'Oturumlar açılamadı',
        description: _viewModel.errorMessage!,
        action: TextButton(
          onPressed: _viewModel.load,
          child: const Text('Tekrar Dene'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _viewModel.load(silent: true),
      child: _viewModel.sessions.isEmpty
          ? const EmptyState(
              icon: AppIcons.mobile,
              title: 'Açık oturum yok',
              description: 'Giriş yapılmış bir cihaz görünmüyor.',
            )
          : ListView.builder(
              padding: EdgeInsets.only(
                top: AppSizes.spaceSmall,
                bottom: widget.bottomPadding,
              ),
              itemCount: _viewModel.sessions.length,
              itemBuilder: (context, index) =>
                  _tile(_viewModel.sessions[index]),
            ),
    );
  }

  Widget _tile(UserSession session) {
    final canOpen = _viewModel.canOpenDetail;

    return Container(
      key: ValueKey('session-${session.id}'),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: context.dividerColor,
            width: AppSizes.divider,
          ),
        ),
      ),
      child: InkWell(
        onTap: canOpen ? () => _openDetail(session) : null,
        child: Padding(
          padding: AppPadding.tileTall,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SessionDeviceIcon(session.deviceType),
              const SizedBox(width: AppSizes.space),
              Expanded(child: _tileContent(session)),
              // Kendi oturumunu kapatmak çıkış demek; o iş "Çıkış Yap"ın.
              if (!session.isCurrent)
                IconButton(
                  onPressed: _viewModel.isWorking
                      ? null
                      : () => _revoke(session),
                  icon: const AppIcon(
                    AppIcons.logout,
                    color: AppColors.danger,
                    size: AppSizes.iconMedium,
                  ),
                ),
              // Ok yalnız ayrıntı açılabiliyorsa.
              if (_viewModel.detailAvailable)
                Padding(
                  padding: const EdgeInsets.only(top: AppSizes.space),
                  child: AppIcon(
                    AppIcons.arrowRight,
                    size: AppSizes.iconSmall,
                    color: context.textTertiary,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tileContent(UserSession session) {
    final subtitle = _subtitle(session);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                session.displayName,
                style: context.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (session.isCurrent) ...[
              const SizedBox(width: AppSizes.spaceSmall),
              const CurrentSessionBadge(),
            ],
          ],
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: AppSizes.spaceTiny),
          Text(
            subtitle,
            style: context.textTheme.labelMedium?.copyWith(
              color: context.textTertiary,
            ),
          ),
        ],
      ],
    );
  }

  /// İkisi de boşsa satır çizilmiyor; "null · null"dan iyi.
  String _subtitle(UserSession session) {
    final parts = <String>[
      if (session.location != null && session.location!.trim().isNotEmpty)
        session.location!,
      if (session.lastAccessedAt != null) session.lastAccessedAt!.asRelative,
    ];

    return parts.join(' · ');
  }
}
