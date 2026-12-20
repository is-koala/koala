import 'package:material_ui/material_ui.dart';
import 'package:koala/product/viewmodels/notifications_viewmodel.dart';
import 'package:koala/product/extensions/context_extensions.dart';
import 'package:koala/product/widgets/my_appbar.dart';
import 'package:koala/product/widgets/notification_view.dart';

/// Çalışanın bildirimleri; gövde [NotificationView].
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key, required this.viewModel});

  final NotificationsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.backgroundColor,
      appBar: MyAppbar(
        title: 'Bildirimler',
        actions: [MarkAllReadAction(viewModel: viewModel)],
      ),
      body: NotificationView(viewModel: viewModel),
    );
  }
}
