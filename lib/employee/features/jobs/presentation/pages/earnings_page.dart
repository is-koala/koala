import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/jobs/models/my_job.dart';
import 'package:koala/employee/features/jobs/models/payout.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/payout_detail_sheet.dart';
import 'package:koala/employee/features/jobs/presentation/widgets/payout_status_badge.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/earnings_viewmodel.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/extensions/date_extensions.dart';
import 'package:koala/product/formatters/turkish_money_formatter.dart';
import 'package:koala/product/formatters/financial_failure_message.dart';
import 'package:koala/product/utils/result.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/my_appbar.dart';

class EarningsPage extends StatefulWidget {
  const EarningsPage({super.key, required this.viewModel});

  final EarningsViewModel viewModel;

  @override
  State<EarningsPage> createState() => _EarningsPageState();
}

class _EarningsPageState extends State<EarningsPage> {
  static const double _spinnerStroke = 2;

  EarningsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel.load();
  }

  Future<void> _openDetail(Payout payout) {
    return PayoutDetailSheet.show(
      context,
      payout: payout,
      jobTitle: _viewModel.assignmentOf(payout)?.job.title,
      onOpenWork: () => _openWork(payout),
    );
  }

  /// Atama çekilemezse toast.
  Future<void> _openWork(Payout payout) async {
    final result = await _viewModel.resolveAssignment(payout);
    if (result == null || !mounted) return;
    switch (result) {
      case Ok(:final value):
        await context.push('/work-detail', extra: MyJob.fromAssignment(value));
      case Failure(:final error):
        AppToast.error(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: const MyAppbar(title: 'Kazançlarım'),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _body(),
      ),
    );
  }

  Widget _body() {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final error = _viewModel.errorMessage;
    if (error != null) return _errorState(error);

    if (_viewModel.payouts.isEmpty) {
      return const EmptyState(
        icon: AppIcons.moneyBag,
        title: 'Henüz bir ödeme almadın.',
        description: 'Tamamlanan işlerinin ödeme çıkışları burada görünecek.',
      );
    }

    return RefreshIndicator(
      onRefresh: _viewModel.load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: AppPadding.primaryAll,
        itemCount: _viewModel.payouts.length + 1,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSizes.spaceSmall),
        itemBuilder: (context, index) {
          if (index == 0) return _summaryCard();
          return _payoutCard(_viewModel.payouts[index - 1]);
        },
      ),
    );
  }

  Widget _errorState(String message) {
    return Center(
      child: Padding(
        padding: AppPadding.primaryAll,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            OutlinedButton(
              onPressed: _viewModel.load,
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryCard() {
    return Container(
      padding: AppPadding.primaryAll,
      decoration: BoxDecoration(
        color: context.payoutSurface,
        borderRadius: AppRadius.innerCircular,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Kazanç Özeti', style: context.textTheme.titleMedium),
          const SizedBox(height: AppSizes.space),
          _summaryRow(
            'Tamamlanan',
            _viewModel.totalsFor(const {PayoutStatus.completed}),
          ),
          const SizedBox(height: AppSizes.spaceSmall),
          _summaryRow(
            'Bekleyen / işlenen',
            _viewModel.totalsFor(const {
              PayoutStatus.pending,
              PayoutStatus.processing,
            }),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, List<CurrencyTotal> totals) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: AppSizes.spaceSmall),
        Flexible(
          child: Text(
            totals
                .map(
                  (total) => TurkishMoneyFormatter.format(
                    total.amount,
                    total.currency,
                  ),
                )
                .join(' + '),
            textAlign: TextAlign.end,
            style: context.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  /// Ödeme satırı; dokununca hakediş detayı açılır. İş adı sunucunun
  /// `jobTitle`'ından, eski sunucuda atama listesinden; yoksa satır adsız ama
  /// yine tıklanabilir.
  Widget _payoutCard(Payout payout) {
    final assignment = _viewModel.assignmentOf(payout);
    final isOpening = _viewModel.openingPayoutId == payout.id;

    return Material(
      color: context.tileColor,
      borderRadius: AppRadius.innerCircular,
      child: InkWell(
        key: ValueKey('payout-${payout.id}'),
        borderRadius: AppRadius.innerCircular,
        onTap: _viewModel.openingPayoutId != null
            ? null
            : () => _openDetail(payout),
        child: Padding(
          padding: AppPadding.card,
          child: _payoutBody(
            payout,
            jobTitle: payout.jobTitle ?? assignment?.job.title,
            isOpening: isOpening,
          ),
        ),
      ),
    );
  }

  Widget _payoutBody(
    Payout payout, {
    required String? jobTitle,
    required bool isOpening,
  }) {
    final ibanTail = payout.ibanTail;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                TurkishMoneyFormatter.format(payout.amount, payout.currency),
                style: context.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (isOpening) ...[
              const SizedBox.square(
                dimension: AppSizes.iconSmall,
                child: CircularProgressIndicator(strokeWidth: _spinnerStroke),
              ),
              const SizedBox(width: AppSizes.spaceSmall),
            ],
            PayoutStatusBadge(status: payout.status),
          ],
        ),
        const SizedBox(height: AppSizes.spaceTiny),
        Text(
          payout.status.description,
          style: context.textTheme.labelMedium?.copyWith(
            color: PayoutStatusBadge.colorOf(payout.status),
          ),
        ),
        if (jobTitle != null) ...[
          const SizedBox(height: AppSizes.spaceSmall),
          Text(jobTitle, style: context.textTheme.bodyMedium),
        ],
        if (ibanTail != null) ...[
          const SizedBox(height: AppSizes.spaceTiny),
          Row(
            children: [
              AppIcon(
                AppIcons.bank,
                size: AppSizes.iconSmall,
                color: context.textSecondary,
              ),
              const SizedBox(width: AppSizes.spaceTiny),
              Text(
                "…$ibanTail IBAN'ına",
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSizes.spaceSmall),
        Text(
          payout.releasedAtOrCreated.toLocal().asShortDate,
          style: context.textTheme.bodySmall?.copyWith(
            color: context.textTertiary,
          ),
        ),
        if (payout.status == PayoutStatus.failed) ...[
          const SizedBox(height: AppSizes.spaceSmall),
          Text(
            FinancialFailureMessage.payout(payout.failureReason),
            style: context.textTheme.bodySmall?.copyWith(
              color: AppColors.danger,
            ),
          ),
        ],
      ],
    );
  }
}
