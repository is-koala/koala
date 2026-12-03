import 'package:material_ui/material_ui.dart';
import 'package:koala/product/viewmodels/settings_viewmodel.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/features/account/presentation/widgets/account_settings_tiles.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_list_tile.dart';
import 'package:koala/product/widgets/theme_mode_sheet.dart';

class BSettingsPage extends StatelessWidget {
  const BSettingsPage({super.key, required this.viewModel});

  final SettingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) => _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    return Scaffold(
      appBar: MyAppbar(title: "Ayarlar", isLarge: true),
      body: SingleChildScrollView(
        child: Padding(
          padding: AppPadding.primaryAll,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [_settingsList(context)],
          ),
        ),
      ),
    );
  }

  Widget _settingsList(BuildContext context) {
    return Column(
      children: [
        // Hesap satırları ortak modülden; firma, şablon ve havuz işverene özgü.
        // Adres "Hesabı Düzenle"nin içinde; ayrı satır aynı ekranı iki yerden
        // açtırıyordu.
        MyListGroup(
          title: 'Hesap',
          children: [
            AccountSettingsTiles.editAccount(context),
            AccountSettingsTiles.changePassword(context),
            AccountSettingsTiles.sessions(context),
          ],
        ),
        MyListGroup(
          title: 'İşletme',
          children: [
            MyListTile(
              icon: AppIcons.building,
              title: "Firma Bilgileri Düzenle",
              onTap: () {
                context.push('/business/company-info');
              },
            ),
            MyListTile(
              icon: AppIcons.fileText,
              title: "İlan Şablonlarım",
              onTap: () => context.push('/business/job-templates'),
            ),
            MyListTile(
              icon: AppIcons.bookmark,
              title: "Yetenek Havuzum",
              onTap: () => context.push('/business/talent-pool'),
            ),
          ],
        ),
        MyListGroup(
          title: 'Tercihler',
          children: [
            AccountSettingsTiles.notificationPreferences(context),
            MyListTile(
              icon: AppIcons.paint,
              title: "Görünüm",
              value: viewModel.themeMode.label,
              onTap: () => ThemeModeSheet.show(context),
            ),
          ],
        ),
        MyListGroup(
          title: 'Gizlilik ve Güvenlik',
          children: [
            AccountSettingsTiles.reports(context),
            AccountSettingsTiles.blockedUsers(context),
          ],
        ),
        MyListGroup(
          children: [
            AccountSettingsTiles.deleteAccount(context),
            MyListTile(
              icon: AppIcons.logout,
              title: "Çıkış Yap",
              onTap: () async {
                await viewModel.logout();
                if (context.mounted) context.go('/auth');
              },
            ),
          ],
        ),
      ],
    );
  }
}
