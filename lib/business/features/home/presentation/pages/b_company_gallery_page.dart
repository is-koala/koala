import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:koala/business/features/home/presentation/viewmodels/b_company_gallery_viewmodel.dart';
import 'package:koala/business/features/home/presentation/widgets/b_gallery_tile.dart';
import 'package:koala/product/models/gallery_image.dart';
import 'package:koala/product/constants/app_icons.dart';
import 'package:koala/product/constants/app_padding.dart';
import 'package:koala/product/constants/app_radius.dart';
import 'package:koala/product/constants/app_sizes.dart';
import 'package:koala/product/constants/upload_limits.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/app_icon.dart';
import 'package:koala/product/widgets/app_toast.dart';
import 'package:koala/product/widgets/confirm_dialog.dart';
import 'package:koala/product/widgets/empty_state.dart';
import 'package:koala/product/widgets/my_appbar.dart';

/// Şirket galerisi yönetimi. Uçlar galerinin tamamını döndürüyor, ekran listeyi
/// hesaplamıyor. Sıralama bırakıldığı anda **galerinin tamamı** tek `PUT` ile
/// gider. Denetimler yalnız `ADMIN`'de: sunucu yetkisize `404` döndürdüğü için
/// düğme yanıltıcı hataya çıkardı.
class BCompanyGalleryPage extends StatefulWidget {
  const BCompanyGalleryPage({super.key, required this.viewModel});

  final BCompanyGalleryViewModel viewModel;

  @override
  State<BCompanyGalleryPage> createState() => _BCompanyGalleryPageState();
}

class _BCompanyGalleryPageState extends State<BCompanyGalleryPage> {
  static const double _spinnerStroke = 2;

  BCompanyGalleryViewModel get viewModel => widget.viewModel;

  List<GalleryImage> get images => viewModel.images;

  bool get canManage => viewModel.canManage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) viewModel.reload();
    });
  }

  void _show(GalleryActionResult result) {
    if (!mounted) return;
    if (result.succeeded) {
      AppToast.success(context, result.message);
    } else {
      AppToast.error(context, result.message);
    }
  }

  Future<void> pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    _show(await viewModel.addImage(picked.path));
  }

  Future<void> onReorder(int oldIndex, int newIndex) async =>
      _show(await viewModel.reorder(oldIndex, newIndex));

  Future<void> setCover(GalleryImage image) async =>
      _show(await viewModel.setCover(image));

  Future<void> remove(GalleryImage image) async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Görseli kaldır',
      message: image.isCover
          ? 'Bu görsel kapak. Kaldırılırsa sıradaki görsel kapak olur.'
          : 'Görsel galeriden kaldırılacak.',
      actionLabel: 'Kaldır',
    );
    if (confirmed != true || !mounted) return;
    _show(await viewModel.remove(image));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(title: 'Şirket Galerisi'),
      body: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) => _body(viewModel),
      ),
    );
  }

  Widget _body(BCompanyGalleryViewModel viewModel) {
    if (viewModel.isLoading && !viewModel.hasCompany) {
      return const Center(child: CircularProgressIndicator());
    }

    final message = viewModel.errorMessage;
    if (message != null && !viewModel.hasCompany) {
      return EmptyState(
        icon: AppIcons.alert,
        title: 'Galeri alınamadı',
        description: message,
        action: OutlinedButton(
          onPressed: viewModel.reload,
          child: const Text('Tekrar Dene'),
        ),
      );
    }

    if (!viewModel.hasCompany) {
      return const EmptyState(
        icon: AppIcons.building,
        title: 'Kayıtlı firmanız yok',
        description:
            'Galeri şirkete ait; bireysel işveren olarak ilan '
            'yayınlıyorsunuz.',
      );
    }

    return ReorderableListView.builder(
      padding: AppPadding.primaryAll,
      header: _header(viewModel),
      // Sürükleme yalnız yetkilide ve istek uçmuyorken; yoksa ikinci `PUT`
      // yanıttan önce giderdi.
      buildDefaultDragHandles: canManage && !viewModel.isGalleryBusy,
      onReorderItem: onReorder,
      itemCount: images.length,
      itemBuilder: (context, index) {
        final image = images[index];

        return BGalleryTile(
          key: ValueKey(image.id),
          image: image,
          position: index + 1,
          canManage: canManage,
          onSetCover: viewModel.isGalleryBusy ? null : () => setCover(image),
          onRemove: viewModel.isGalleryBusy ? null : () => remove(image),
        );
      },
    );
  }

  Widget _header(BCompanyGalleryViewModel viewModel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _intro(),
        const SizedBox(height: AppSizes.spaceMedium),
        if (canManage) ...[_addButton(viewModel), _limitNotice(viewModel)],
        if (images.isEmpty) _emptyGallery(),
        const SizedBox(height: AppSizes.space),
      ],
    );
  }

  Widget _intro() {
    return Text(
      canManage
          ? 'İş yerinizin fotoğrafları ilan sayfanızda görünür. Sıralamak '
                'için bir görsele basılı tutup sürükleyin; ilk sıradaki '
                'görsel kapak olmak zorunda değil, kapağı siz seçersiniz.'
          : 'İş yerinizin fotoğrafları ilan sayfanızda görünür. Galeriyi '
                'yalnızca şirketin yöneticisi düzenleyebilir.',
      style: context.textTheme.bodySmall?.copyWith(
        color: context.textSecondary,
        height: 1.5,
      ),
    );
  }

  Widget _addButton(BCompanyGalleryViewModel viewModel) {
    final canAdd = viewModel.canAddGalleryImage && !viewModel.isGalleryBusy;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: canAdd ? pickImage : null,
        icon: viewModel.isGalleryBusy
            ? SizedBox.square(
                dimension: AppSizes.iconSmall,
                child: CircularProgressIndicator(
                  strokeWidth: _spinnerStroke,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    context.accentColor,
                  ),
                ),
              )
            : const AppIcon(AppIcons.plus, size: AppSizes.iconSmall),
        label: const Text('Görsel Ekle'),
        style: OutlinedButton.styleFrom(
          foregroundColor: context.accentColor,
          side: BorderSide(color: context.accentColor),
          textStyle: context.textTheme.labelLarge,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.innerCircular,
          ),
        ),
      ),
    );
  }

  Widget _limitNotice(BCompanyGalleryViewModel viewModel) {
    final isFull = !viewModel.canAddGalleryImage;

    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.spaceSmall),
      child: Text(
        isFull
            ? 'Galeri dolu (${images.length}/${UploadLimits.maxGalleryImages}). '
                  'Yeni görsel eklemek için önce birini kaldırın.'
            : '${images.length}/${UploadLimits.maxGalleryImages} görsel · '
                  '${UploadLimits.imageRuleLabel}',
        style: context.textTheme.bodySmall?.copyWith(
          color: context.textTertiary,
        ),
      ),
    );
  }

  Widget _emptyGallery() {
    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.sectionSpace),
      child: Column(
        children: [
          AppIcon(
            AppIcons.gallery,
            size: AppSizes.iconHuge,
            color: context.dividerColor,
          ),
          const SizedBox(height: AppSizes.spaceMedium),
          Text(
            'Galeride görsel yok',
            style: context.textTheme.titleSmall?.copyWith(
              color: context.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
