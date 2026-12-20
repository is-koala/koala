import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/features/transport/presentation/viewmodels/boarding_link_viewmodel.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_button.dart';

/// Biniş bağlantısının onayı ve sonucu; gönderim [BoardingLinkViewModel]'da.
class BoardingLinkPage extends StatelessWidget {
  const BoardingLinkPage({
    super.key,
    required this.viewModel,
    required this.homeRoute,
  });

  final BoardingLinkViewModel viewModel;
  final String homeRoute;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    final result = viewModel.result;

    return Scaffold(
      appBar: const MyAppbar(title: 'Servis binişi', showBackButton: false),
      body: SafeArea(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (viewModel.awaitingConfirmation)
                Text(
                  viewModel.confirmationMessage,
                  key: const ValueKey('boarding-link-confirm-message'),
                  style: context.textTheme.bodyMedium,
                )
              else if (result == null)
                Column(
                  key: const ValueKey('boarding-link-sending'),
                  children: [
                    const SizedBox(height: AppSizes.spaceLarge),
                    CircularProgressIndicator(color: context.accentColor),
                    const SizedBox(height: AppSizes.space),
                    Text(
                      'Biniş gönderiliyor…',
                      style: context.textTheme.bodyMedium,
                    ),
                  ],
                )
              else
                result,
              const Spacer(),
              if (viewModel.awaitingConfirmation) ...[
                MyButton(
                  key: const ValueKey('boarding-link-confirm'),
                  title: 'Binişi Kaydet',
                  onPressed: () => unawaited(viewModel.send()),
                ),
                const SizedBox(height: AppSizes.spaceSmall),
                TextButton(
                  key: const ValueKey('boarding-link-cancel'),
                  onPressed: () => context.go(homeRoute),
                  child: const Text('Vazgeç'),
                ),
              ] else
                MyButton(
                  key: const ValueKey('boarding-link-done'),
                  title: 'Tamam',
                  onPressed: result == null
                      ? null
                      : () => context.go(homeRoute),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
