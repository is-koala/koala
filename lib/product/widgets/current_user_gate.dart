import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:provider/provider.dart';

/// Oturum sahibine dayanan sayfanın kapısı: [UserProvider]'da kullanıcı yoksa
/// yükler, gelince [child]'ı kurar. İçerideki sayfa kullanıcıyı
/// `UserProvider.requireUser` ile okur.
///
/// Kullanıcı rotayla (`extra`) taşınmaz: kopya, alt ekran (adres, kimlik)
/// provider'ı tazeleyince bayatlıyor. Tek kaynak provider.
class CurrentUserGate extends StatefulWidget {
  const CurrentUserGate({super.key, required this.title, required this.child});

  /// Yüklenirken ve hata durumunda üst çubukta görünen başlık; sayfanınkiyle
  /// aynı olmalı ki açılışta başlık değişmesin.
  final String title;

  final Widget child;

  @override
  State<CurrentUserGate> createState() => _CurrentUserGateState();
}

class _CurrentUserGateState extends State<CurrentUserGate> {
  @override
  void initState() {
    super.initState();
    // Kuruluşta bildirim "build içinde setState" ile düşürürdü.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<UserProvider>();
      if (provider.user == null) provider.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UserProvider>();
    if (provider.user != null) return widget.child;

    return Scaffold(
      appBar: MyAppbar(title: widget.title),
      body: provider.hasError && !provider.isLoading
          ? EmptyState(
              icon: AppIcons.user,
              title: 'Profil bilgisi alınamadı',
              description: provider.errorMessage ?? 'Lütfen tekrar deneyin.',
              action: TextButton(
                onPressed: provider.load,
                child: const Text('Tekrar Dene'),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
