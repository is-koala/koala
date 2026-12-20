import 'package:material_ui/material_ui.dart';
import 'package:koala/product/viewmodels/settings_viewmodel.dart';
import 'package:go_router/go_router.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/features/account/presentation/widgets/account_settings_tiles.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/my_list_tile.dart';
import 'package:koala/product/widgets/theme_mode_sheet.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.viewModel});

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
            children: [settingsList(context)],
          ),
        ),
      ),
    );
  }

  Column settingsList(BuildContext context) {
    return Column(
      children: [
        // Hesap satırları ortak modülden; kazançlar ve iş alarmları çalışana
        // özgü. Sıra en sık açılandan en seyreğe.
        MyListGroup(
          title: 'Hesap',
          children: [
            AccountSettingsTiles.editAccount(context),
            AccountSettingsTiles.changePassword(context),
            AccountSettingsTiles.sessions(context),
          ],
        ),
        MyListGroup(
          title: 'İşlerim',
          children: [
            MyListTile(
              icon: AppIcons.moneyBag,
              title: 'Kazançlarım',
              onTap: () => context.push('/earnings'),
            ),
            MyListTile(
              icon: AppIcons.notification,
              title: 'İş Alarmlarım',
              onTap: () => context.push('/job-alerts'),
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
