import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/employee/features/chat/models/chat_participant.dart';
import 'package:koala/employee/features/chat/presentation/viewmodels/chat_viewmodel.dart';
import 'package:koala/employee/features/chat/presentation/widgets/chat_participants_sheet.dart';
import 'package:koala/employee/features/profile/models/public_profile_args.dart';
import 'package:koala/product/router/business_routes.dart';
import 'package:koala/product/router/employee_routes.dart';
import 'package:koala/product/widgets/app_toast.dart';

/// İki sohbet sayfasının ortak ekran tarafı: metin kutusu, kaydırma,
/// katılımcılar ve profile geçiş. Durum [ChatViewModel]'de.
mixin ChatThreadView<T extends StatefulWidget> on State<T> {
  final TextEditingController messageController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  ChatViewModel get chatViewModel;

  /// Bağlanan ViewModel; üst widget yenisini verirse değişir.
  late ChatViewModel _bound;

  VoidCallback? get onTitleTap =>
      chatViewModel.chat.isGroup ? openParticipants : null;

  /// `initState`'te çağrılır.
  void startChat() {
    _bound = chatViewModel;
    _bound.addListener(_onThreadChanged);
    _scheduleLoad(_bound);
  }

  /// `didUpdateWidget`'ta çağrılır; ViewModel değiştiyse yenisini yükler.
  void syncChat() {
    if (identical(_bound, chatViewModel)) return;
    _bound.removeListener(_onThreadChanged);
    startChat();
  }

  /// `dispose`'ta çağrılır. ViewModel'i sahibi kapatır.
  void stopChat() {
    _bound.removeListener(_onThreadChanged);
    messageController.dispose();
    scrollController.dispose();
  }

  void _onThreadChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !scrollController.hasClients) return;
      scrollController.jumpTo(scrollController.position.maxScrollExtent);
    });
  }

  void _scheduleLoad(ChatViewModel viewModel) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !identical(_bound, viewModel)) return;
      viewModel.load();
    });
  }

  Future<void> loadThread() => chatViewModel.load();

  Future<void> sendMessage() async {
    final viewModel = chatViewModel;
    final outcome = await viewModel.send(messageController.text);
    if (!mounted || !identical(_bound, viewModel)) return;

    if (outcome.sent) {
      messageController.clear();
      return;
    }
    // Metin temizlenmiyor; kullanıcı yazdığını kaybetmesin.
    if (outcome.error case final error?) AppToast.error(context, error);
  }

  /// Katılımcılar sheet'i (#182); kendi satırın yalnız çalışan kabuğunda
  /// dokunulabilir.
  void openParticipants() {
    final viewModel = chatViewModel;
    ChatParticipantsSheet.show(
      context,
      chat: viewModel.chat,
      participants: viewModel.thread.participants,
      currentUserId: viewModel.currentUserId,
      onOpenProfile: openProfile,
      onOpenOwnProfile: viewModel.asEmployer ? null : openOwnProfile,
    );
  }

  /// Profili kabuğun kendi sayfasında açar: işverenin aday sayfası çalışanı,
  /// çalışanın herkese açık profili işvereni geri çevirir.
  void openProfile(ChatParticipant participant) {
    final viewModel = chatViewModel;
    if (viewModel.asEmployer) {
      context.push(BusinessRoutes.userProfile, extra: participant.id);
      return;
    }
    context.push(
      EmployeeRoutes.publicProfile(participant.id),
      extra: PublicProfileArgs.fromParticipant(
        participant,
        jobId: viewModel.chat.jobId,
      ),
    );
  }

  /// `go`: sekme yığının tabanı.
  void openOwnProfile() => context.go(EmployeeRoutes.ownProfile);
}
