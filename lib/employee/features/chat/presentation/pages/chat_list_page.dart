import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/chat/presentation/viewmodels/chat_list_viewmodel.dart';
import 'package:koala/employee/features/chat/presentation/widgets/chat_list_tile.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';

class ChatListPage extends StatefulWidget {
  const ChatListPage({super.key, required this.viewModel});

  final ChatListViewModel viewModel;

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage>
    with AutomaticKeepAliveClientMixin<ChatListPage> {
  ChatListViewModel get _controller => widget.viewModel;

  bool? _wasOnChatTab;

  static const String _tabLocation = '/chat';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  /// Sekmeye her dönüşte sessizce tazeler. Sayfa canlı tutulduğu için
  /// `initState` tekrar çalışmıyor ve ödemeyle kurulan grup için canlı olay
  /// yok; grup ancak yeniden çekilince listeye düşüyor.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (GoRouter.maybeOf(context) == null) return;

    final isOnChatTab =
        GoRouterState.of(context).matchedLocation == _tabLocation;
    final wasOnChatTab = _wasOnChatTab;
    _wasOnChatTab = isOnChatTab;
    if (wasOnChatTab != false || !isOnChatTab) return;

    unawaited(_controller.refresh());
  }

  Future<void> _load() => _controller.load();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      appBar: MyAppbar(title: "Sohbetlerim", showBackButton: false),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => _body(),
      ),
    );
  }

  /// Denetleyici canlı kalınca sohbetler yeniden çekilmez, abonelik kopmaz.
  @override
  bool get wantKeepAlive => true;

  Widget _body() {
    if (_controller.isLoading && _controller.conversations.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final error = _controller.errorMessage;
    if (error != null && _controller.conversations.isEmpty) {
      return _errorState(error);
    }

    if (_controller.conversations.isEmpty) return _emptyState();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _controller.conversations.length,
        itemBuilder: (context, index) {
          final chat = _controller.conversations[index];
          return ChatListTile(chat: chat, onReturn: _load);
        },
      ),
    );
  }

  Widget _emptyState() {
    return const EmptyState(
      icon: AppIcons.chat,
      title: 'Henüz sohbetin yok',
      description: 'Bir ilana başvurduğunda işverenle sohbet burada açılır.',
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
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.textSecondary,
              ),
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            OutlinedButton(onPressed: _load, child: const Text('Tekrar Dene')),
          ],
        ),
      ),
    );
  }
}
