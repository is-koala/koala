import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/chat/presentation/providers/chat_thread_controller.dart';
import 'package:koala/employee/features/chat/presentation/viewmodels/chat_viewmodel.dart';
import 'package:koala/employee/features/chat/presentation/widgets/blocked_notice.dart';
import 'package:koala/employee/features/chat/presentation/widgets/chat_app_bar.dart';
import 'package:koala/employee/features/chat/presentation/widgets/chat_thread_view.dart';
import 'package:koala/employee/features/chat/presentation/widgets/message_bubble.dart';
import 'package:koala/employee/features/chat/presentation/widgets/message_textfield.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/dismiss_keyboard_on_tap.dart';

class BChatPage extends StatefulWidget {
  final ChatViewModel viewModel;

  const BChatPage({super.key, required this.viewModel});

  @override
  State<BChatPage> createState() => _BChatPageState();
}

class _BChatPageState extends State<BChatPage> with ChatThreadView {
  @override
  ChatViewModel get chatViewModel => widget.viewModel;

  ChatViewModel get _viewModel => widget.viewModel;

  ChatThreadController get thread => _viewModel.thread;

  @override
  void initState() {
    super.initState();
    startChat();
  }

  @override
  void didUpdateWidget(covariant BChatPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncChat();
  }

  @override
  void dispose() {
    stopChat();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        backgroundColor: context.backgroundColor,
        appBar: ChatAppBar(
          chat: _viewModel.chat,
          isTyping: thread.isCounterpartTyping,
          onTitleTap: onTitleTap,
        ),
        body: Column(
          children: [
            // Kutu klavyenin üstünde; kapatmanın başka yolu yok.
            Expanded(child: DismissKeyboardOnTap(child: _messageList())),
            _composer(),
          ],
        ),
      ),
    );
  }

  /// Mesaj kutusu; sohbet kapalı ya da engelliyse yerine [BlockedNotice].
  Widget _composer() {
    final notice = _viewModel.composerNotice;
    if (notice != null) {
      return _viewModel.isComposerGated
          ? BlockedNotice(
              message: notice,
              icon: AppIcons.info,
              iconColor: context.textSecondary,
            )
          : BlockedNotice(message: notice);
    }

    return MessageTextField(
      controller: messageController,
      onSendMessage: sendMessage,
      isSending: thread.isSending,
      onChanged: (_) => thread.notifyTyping(),
      onAddPressed: () {},
    );
  }

  Widget _messageList() {
    final messages = thread.messages;

    if (thread.isLoading && messages.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final error = _viewModel.errorMessage;
    if (error != null && messages.isEmpty) return _errorState(error);

    if (messages.isEmpty) {
      return Center(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Text(
            'Henüz mesaj yok. İlk mesajı sen yaz.',
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.textTertiary,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: AppPadding.primaryAll,
      itemCount: messages.length,
      itemBuilder: (context, index) {
        final message = messages[index];

        return MessageBubble(
          message: message,
          isNextSameSender: ChatViewModel.isNextSameSender(messages, index),
          sender: _viewModel.senderFor(message),
          seenBy: _viewModel.readersFor(message),
        );
      },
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
            OutlinedButton(
              onPressed: loadThread,
              child: const Text('Tekrar Dene'),
            ),
          ],
        ),
      ),
    );
  }
}
