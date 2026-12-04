import 'package:material_ui/material_ui.dart';
import 'package:koala/business/features/home/models/company_contact.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_company_contacts_viewmodel.dart';
import 'package:koala/employee/features/profile/presentation/widgets/profile_avatar.dart';
import 'package:koala/product/constants/app_colors.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/option_sheet.dart';
import 'package:koala/product/widgets/app_bottom_sheet.dart';
import 'package:koala/product/widgets/my_button.dart';
import 'package:koala/product/widgets/my_textfield.dart';

class BCompanyContactsPage extends StatefulWidget {
  const BCompanyContactsPage({super.key, required this.viewModel});

  final BCompanyContactsViewModel viewModel;

  @override
  State<BCompanyContactsPage> createState() => _BCompanyContactsPageState();
}

class _BCompanyContactsPageState extends State<BCompanyContactsPage> {
  static const double _avatarSize = 48;

  BCompanyContactsViewModel get _viewModel => widget.viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _viewModel.load();
    });
  }

  Future<void> _invite() async {
    if (_viewModel.inviteBusy) return;

    final sent = await _InviteContactSheet.show(context);
    if (sent == null || !mounted) return;

    final error = await _viewModel.invite(email: sent.email, role: sent.role);
    if (!mounted) return;
    if (error == null) {
      AppToast.success(context, 'Davet gönderildi');
    } else {
      AppToast.error(context, error);
    }
  }

  Future<void> _remove(CompanyContact contact) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Yetkiliyi çıkar',
      message: '${contact.user.fullName} şirket yetkililerinden çıkarılsın mı?',
      actionLabel: 'Çıkar',
    );
    if (confirmed != true || !mounted) return;

    final error = await _viewModel.remove(contact);
    if (!mounted) return;
    if (error == null) {
      AppToast.success(context, 'Yetkili çıkarıldı');
    } else {
      AppToast.error(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _scaffold(),
    );
  }

  Widget _scaffold() {
    final canManage = _viewModel.canManage;

    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(
        title: 'Şirket Yetkilileri',
        actions: [
          if (canManage)
            IconButton(
              tooltip: 'Yetkili Davet Et',
              icon: AppIcon(
                AppIcons.plus,
                color: context.textPrimary,
                size: AppSizes.icon,
              ),
              onPressed: _invite,
            ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final contacts = _viewModel.contacts;
    if (_viewModel.isLoading && contacts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = _viewModel.errorMessage;
    if (message != null && contacts.isEmpty) {
      return EmptyState(
        icon: AppIcons.alert,
        title: 'Yetkililer alınamadı',
        description: message,
        action: OutlinedButton(
          onPressed: _viewModel.load,
          child: const Text('Tekrar Dene'),
        ),
      );
    }

    if (contacts.isEmpty) {
      return const EmptyState(
        icon: AppIcons.userMultiple,
        title: 'Henüz yetkili yok',
        description: 'Şirkete başka bir Koala kullanıcısını davet edin.',
      );
    }

    return RefreshIndicator(
      onRefresh: _viewModel.load,
      child: ListView.separated(
        padding: AppPadding.primaryAll,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: contacts.length,
        separatorBuilder: (context, index) =>
            const SizedBox(height: AppSizes.spaceSmall),
        itemBuilder: (context, index) => _contactCard(contacts[index]),
      ),
    );
  }

  Widget _contactCard(CompanyContact contact) {
    return Material(
      color: context.tileColor,
      borderRadius: AppRadius.innerCircular,
      child: Padding(
        padding: AppPadding.card,
        child: Row(
          children: [
            ProfileAvatar(
              imageUrl: contact.user.profilePictureUrl,
              size: _avatarSize,
            ),
            const SizedBox(width: AppSizes.space),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact.user.fullName,
                    style: context.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSizes.smallGap),
                  _roleBadge(contact.role),
                ],
              ),
            ),
            if (_viewModel.canManage)
              IconButton(
                tooltip: 'Yetkiliyi çıkar',
                onPressed: () => _remove(contact),
                icon: AppIcon(
                  AppIcons.close,
                  color: AppColors.danger,
                  size: AppSizes.iconMedium,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _roleBadge(CompanyContactRole role) {
    final color = role == CompanyContactRole.admin
        ? context.accentColor
        : context.textTertiary;

    return Container(
      padding: AppPadding.badge,
      decoration: BoxDecoration(
        color: color.withValues(alpha: AppColors.surfaceTintAlpha),
        borderRadius: AppRadius.smallCircular,
      ),
      child: Text(
        role.displayName,
        style: context.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InviteDraft {
  const _InviteDraft({required this.email, required this.role});

  final String email;
  final CompanyContactRole role;
}

class _InviteContactSheet extends StatefulWidget {
  const _InviteContactSheet();

  static Future<_InviteDraft?> show(BuildContext context) {
    return AppBottomSheet.show<_InviteDraft>(
      context,
      builder: (_) => const _InviteContactSheet(),
    );
  }

  @override
  State<_InviteContactSheet> createState() => _InviteContactSheetState();
}

class _InviteContactSheetState extends State<_InviteContactSheet> {
  final _emailController = TextEditingController();
  CompanyContactRole _role = CompanyContactRole.staff;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppBottomSheet(
      title: 'Yetkili Davet Et',
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MyTextfield(
              labelText: 'E-posta',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: AppSizes.spaceMedium),
            _roleField(context),
            const SizedBox(height: AppSizes.spaceLarge),
            MyButton(onPressed: _submit, title: 'Davet Gönder'),
          ],
        ),
      ),
    );
  }

  Widget _roleField(BuildContext context) {
    return Material(
      color: context.tileColor,
      borderRadius: AppRadius.innerCircular,
      child: InkWell(
        borderRadius: AppRadius.innerCircular,
        onTap: () async {
          final selected = await OptionSheet.show<CompanyContactRole>(
            context,
            title: 'Rol',
            options: CompanyContactRole.values,
            labelOf: (role) => role.displayName,
            selected: _role,
          );
          if (selected == null || !mounted) return;
          setState(() => _role = selected);
        },
        child: Padding(
          padding: AppPadding.tileTall,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Rol · ${_role.displayName}',
                  style: context.textTheme.bodyMedium,
                ),
              ),
              AppIcon(
                AppIcons.arrowRight,
                size: AppSizes.iconMedium,
                color: context.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _submit() {
    final email = _emailController.text.trim();
    if (email.isEmpty) {
      AppToast.error(context, 'E-posta adresi boş bırakılamaz');
      return;
    }
    Navigator.pop(context, _InviteDraft(email: email, role: _role));
  }
}
