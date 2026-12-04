import 'package:material_ui/material_ui.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:provider/provider.dart';

/// Oturum sahibine dayanan sayfanın kapısı: [UserRepository]'da kullanıcı yoksa
/// yükler, gelince [child]'ı kurar. İçerideki sayfa kullanıcıyı
/// `UserRepository.requireUser` ile okur.
///
/// Kullanıcı rotayla (`extra`) taşınmaz: kopya, alt ekran (adres, kimlik)
/// depoyu tazeleyince bayatlıyor. Tek kaynak depo.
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
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Kuruluşta bildirim "build içinde setState" ile düşürürdü.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<UserRepository>().user == null) _load();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await context.read<UserRepository>().load();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _error = result.errorOrNull?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasUser = context.select<UserRepository, bool>(
      (users) => users.user != null,
    );
    if (hasUser) return widget.child;

    final error = _error;
    return Scaffold(
      appBar: MyAppbar(title: widget.title),
      body: error != null && !_loading
          ? EmptyState(
              icon: AppIcons.user,
              title: 'Profil bilgisi alınamadı',
              description: error,
              action: TextButton(
                onPressed: _load,
                child: const Text('Tekrar Dene'),
              ),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }
}
