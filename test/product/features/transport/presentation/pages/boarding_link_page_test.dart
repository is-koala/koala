import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koala/product/features/transport/models/boarding.dart';
import 'package:koala/product/features/transport/presentation/pages/boarding_link_page.dart';
import 'package:koala/product/features/transport/presentation/widgets/boarding_result_panel.dart';
import 'package:koala/product/features/transport/presentation/viewmodels/boarding_link_viewmodel.dart';
import 'package:koala/product/widgets/view_model_host.dart';

import '../../../../../support/boarding_fixtures.dart';
import '../../../../../support/pump.dart';

void main() {
  late List<BoardingToken> submitted;

  setUp(() => submitted = []);

  Future<void> pump(
    WidgetTester tester, {
    required String token,
    BoardingTokenKind accepted = BoardingTokenKind.shuttle,
    Brightness brightness = Brightness.light,
  }) async {
    await pumpInApp(
      tester,
      ViewModelHost(
        create: (context) => BoardingLinkViewModel(
          token: token,
          acceptedKind: accepted,
          submit: (token, capturedAt) async {
            submitted.add(token);
            return const BoardingResultPanel(
              tone: BoardingResultTone.success,
              message: 'Binişiniz kaydedildi.',
            );
          },
        ),
        builder: (context, viewModel) =>
            BoardingLinkPage(viewModel: viewModel, homeRoute: '/jobs'),
      ),
      brightness: brightness,
    );
    await tester.pumpAndSettle();
  }

  for (final brightness in Brightness.values) {
    testWidgets('doğru taraftaki bağlantı onaydan sonra bir kez gönderilir '
        '(${brightness.name})', (tester) async {
      await pump(tester, token: shuttleTokenValue, brightness: brightness);

      expect(submitted, isEmpty, reason: 'Açılış biniş yazmamalı');
      expect(
        find.text('Bu servise bindiğinizi kaydetmek üzeresiniz.'),
        findsOne,
      );

      await tester.tap(find.byKey(const ValueKey('boarding-link-confirm')));
      await tester.pumpAndSettle();

      expect(submitted.single.subjectId, shuttleUuid);
      expect(find.text('Binişiniz kaydedildi.'), findsOne);
      expect(find.byKey(const ValueKey('boarding-link-confirm')), findsNothing);
    });
  }

  testWidgets('vazgeçilen bağlantı gönderilmez', (tester) async {
    await pump(tester, token: shuttleTokenValue);

    final viewModel = tester
        .widget<BoardingLinkPage>(find.byType(BoardingLinkPage))
        .viewModel;
    expect(viewModel.awaitingConfirmation, isTrue);
    expect(find.byKey(const ValueKey('boarding-link-cancel')), findsOne);
    expect(submitted, isEmpty);
  });

  testWidgets('işveren oturumunda onay çalışanın binişini söyler', (
    tester,
  ) async {
    await pump(
      tester,
      token: workerTokenValue,
      accepted: BoardingTokenKind.worker,
    );

    expect(
      find.text('Bu çalışanın servise bindiğini kaydetmek üzeresiniz.'),
      findsOne,
    );
    expect(submitted, isEmpty);
  });

  testWidgets('bozuk t gönderilmez, geçersiz denir', (tester) async {
    await pump(tester, token: 's1.bozuk');

    expect(submitted, isEmpty);
    expect(find.text(BoardingLinkViewModel.invalidMessage), findsOne);
    expect(find.byKey(const ValueKey('boarding-link-confirm')), findsNothing);
  });

  testWidgets('çalışan QR\'ı işçi oturumunda gönderilmez', (tester) async {
    await pump(tester, token: workerTokenValue);

    expect(submitted, isEmpty);
    expect(
      find.text(
        BoardingLinkViewModel.wrongSideMessage(BoardingTokenKind.shuttle),
      ),
      findsOne,
    );
  });

  testWidgets('servis QR\'ı işveren oturumunda gönderilmez', (tester) async {
    await pump(
      tester,
      token: shuttleTokenValue,
      accepted: BoardingTokenKind.worker,
    );

    expect(submitted, isEmpty);
    expect(
      find.text(
        BoardingLinkViewModel.wrongSideMessage(BoardingTokenKind.worker),
      ),
      findsOne,
    );
  });
}
