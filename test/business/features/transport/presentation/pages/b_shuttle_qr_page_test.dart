import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koala/business/features/transport/presentation/pages/b_shuttle_qr_page.dart';
import 'package:koala/product/features/transport/presentation/widgets/boarding_qr_view.dart';
import 'package:koala/business/features/transport/presentation/viewmodels/b_shuttle_qr_viewmodel.dart';
import 'package:koala/product/features/transport/services/transport_service.dart';
import 'package:koala/product/widgets/view_model_host.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../support/boarding_fixtures.dart';
import '../../../../../support/fake_api.dart';
import '../../../../../support/pump.dart';

FakeApiResponse _data(Object? data) =>
    FakeApiResponse(statusCode: 200, body: {'success': true, 'data': data});

void main() {
  Future<FakeApi> pump(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
    Future<void> Function(ShareParams params)? share,
  }) async {
    final api = FakeApi(
      handler: (options) {
        final isStatic = options.queryParameters['static'] == true;
        return _data(
          isStatic
              ? boardingQrJson(isStatic: true, refreshAt: null, expiresAt: null)
              : boardingQrJson(),
        );
      },
    );
    await pumpInApp(
      tester,
      ViewModelHost(
        create: (_) => BShuttleQrViewModel(
          shuttleId: shuttleUuid,
          shuttleName: 'Anadolu yakası servisi',
          transportService: TransportService.withClient(api.client),
        ),
        builder: (context, viewModel) =>
            BShuttleQrPage(viewModel: viewModel, share: share),
      ),
      brightness: brightness,
    );
    await tester.pumpAndSettle();
    return api;
  }

  for (final brightness in Brightness.values) {
    testWidgets('dönen QR açılır, basılıya geçilince static istenir '
        '(${brightness.name})', (tester) async {
      final api = await pump(tester, brightness: brightness);

      expect(api.requests.single.queryParameters, {'static': false});
      expect(find.byType(BoardingQrView), findsOne);
      expect(find.text(BShuttleQrPage.rotatingNote), findsOne);

      await tester.tap(find.byKey(const ValueKey('b-shuttle-qr-mode-static')));
      await tester.pumpAndSettle();

      expect(api.requests.last.queryParameters, {'static': true});
      expect(find.text(BShuttleQrPage.staticNote), findsOne);
    });
  }

  testWidgets('QR yenileme onaysız gitmez', (tester) async {
    final api = await pump(tester);

    await tester.ensureVisible(
      find.byKey(const ValueKey('b-shuttle-qr-rotate')),
    );
    await tester.tap(find.byKey(const ValueKey('b-shuttle-qr-rotate')));
    await tester.pumpAndSettle();
    expect(find.text(BShuttleQrPage.rotateMessage), findsOne);

    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(api.requests.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('onaylanan yenileme POST eder ve yeni QR\'ı gösterir', (
    tester,
  ) async {
    final api = await pump(tester);

    await tester.ensureVisible(
      find.byKey(const ValueKey('b-shuttle-qr-rotate')),
    );
    await tester.tap(find.byKey(const ValueKey('b-shuttle-qr-rotate')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yenile'));
    await tester.pumpAndSettle();

    final post = api.requests.singleWhere((r) => r.method == 'POST');
    expect(post.path, '/shuttles/$shuttleUuid/qr/rotate');
    expect(find.byType(BoardingQrView), findsOne);
  });

  testWidgets('basılı QR yazdırılabilir PNG olarak paylaşılır; dönen QR '
      'paylaşılmaz (#231)', (tester) async {
    final shared = <ShareParams>[];
    await pump(tester, share: (params) async => shared.add(params));

    expect(find.byKey(const ValueKey('b-shuttle-qr-share')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('b-shuttle-qr-mode-static')));
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('b-shuttle-qr-share'));
    await tester.ensureVisible(button);
    // PNG kodlaması gerçek olay döngüsünde çalışıyor.
    await tester.runAsync(() async {
      await tester.tap(button);
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    final params = shared.single;
    expect(params.fileNameOverrides, [BShuttleQrPage.shareFileName]);
    final file = params.files!.single;
    expect(file.mimeType, 'image/png');
    final bytes = await tester.runAsync(file.readAsBytes);
    expect(bytes!.sublist(0, 4), [0x89, 0x50, 0x4E, 0x47]);
  });
}
