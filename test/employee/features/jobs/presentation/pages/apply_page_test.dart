import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/jobs/presentation/pages/apply_page.dart';
import 'package:koala/employee/features/jobs/presentation/providers/apply_provider.dart';
import 'package:koala/employee/features/jobs/presentation/viewmodels/apply_viewmodel.dart';
import 'package:koala/employee/features/jobs/services/job_application_service.dart';
import 'package:koala/employee/features/profile/presentation/providers/user_provider.dart';
import 'package:koala/product/theme/theme.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:provider/provider.dart';

import '../../../../../support/fake_api.dart';
import '../../../../../support/fixtures.dart';
import '../../../../../support/keyboard.dart';

/// Rotanın kurduğu gibi: ViewModel ekranla birlikte yaşar.
Widget _applyPage() => ViewModelHost(
  create: (context) => ApplyViewModel(
    job: buildJob(),
    users: context.read<UserProvider>(),
    applications: context.read<ApplyProvider>(),
  ),
  builder: (context, viewModel) => ApplyPage(viewModel: viewModel),
);

/// Başvuru formu: ön yazı yazılırken alt çubuk klavyenin üstünde kalıyor ve
/// boş alana dokunmak klavyeyi kapatıyor (is-koala/koala#190).
Future<void> _pumpApply(WidgetTester tester, Brightness brightness) async {
  final api = FakeApi(
    handler: (_) => const FakeApiResponse(
      statusCode: 200,
      body: {'success': true, 'data': []},
    ),
  );

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => ApplyProvider(
            service: JobApplicationService.withClient(api.client),
          ),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              UserProvider(userService: UserService.withClient(api.client)),
        ),
      ],
      child: MaterialApp(
        theme: brightness == Brightness.dark ? darkTheme : lightTheme,
        home: _applyPage(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      '${brightness.name} tema: alt çubuk klavyenin üstüne çıkar, boş alana '
      'dokununca ön yazı odağı düşer',
      (tester) async {
        await _pumpApply(tester, brightness);
        await showKeyboard(tester);

        await expectAboveKeyboard(tester, findBottomBarButton());
        await expectTapOutsideDropsFocus(tester, find.byType(TextField));
      },
    );
  }

  // Regresyon: uygulama açılır açılmaz (profil sekmesi hiç açılmadan)
  // başvuruya gelinince kullanıcı yüklenmemişti; ekran eksik yokmuş gibi
  // görünüyor, sunucu başvuruyu kimlik eksiğiyle reddediyordu.
  testWidgets('kullanıcı yüklenmemişse ekran onu çeker ve eksikleri gösterir', (
    tester,
  ) async {
    final api = FakeApi(
      handler: (request) => switch (request.path) {
        '/users/me' => const FakeApiResponse(
          statusCode: 200,
          body: {
            'success': true,
            'data': {
              'id': 'worker-1',
              'firstName': 'Ali',
              'lastName': 'Çalışan',
              'email': 'ali@example.com',
              'isEmployer': false,
              'identityVerified': false,
            },
          },
        ),
        _ => const FakeApiResponse(
          statusCode: 200,
          body: {'success': true, 'data': []},
        ),
      },
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => ApplyProvider(
              service: JobApplicationService.withClient(api.client),
            ),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                UserProvider(userService: UserService.withClient(api.client)),
          ),
        ],
        child: MaterialApp(theme: lightTheme, home: _applyPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(api.requests.any((r) => r.path == '/users/me'), isTrue);
    expect(find.text('Kimliğini doğrula'), findsOneWidget);
    expect(find.text('Önce Eksikleri Tamamla'), findsOneWidget);
  });
}
