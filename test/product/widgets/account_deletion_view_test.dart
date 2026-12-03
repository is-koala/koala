import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koala/product/models/account_deletion.dart';
import 'package:koala/product/network/api_exception.dart';
import 'package:koala/product/features/account/presentation/viewmodels/account_deletion_viewmodel.dart';
import 'package:koala/product/widgets/account_deletion_view.dart';
import 'package:koala/product/widgets/view_model_host.dart';

import '../../support/pump.dart';
import '../../support/keyboard.dart';

void main() {
  testWidgets('silme isteğini açık onaydan sonra gerekçesiyle gönderir', (
    tester,
  ) async {
    String? sentReason;
    final requestCompleter = Completer<AccountDeletion>();

    await pumpInApp(
      tester,
      _deletionView(
        request: ({reason}) {
          sentReason = reason;
          return requestCompleter.future;
        },
      ),
    );

    expect(find.text('Hesap silme talebi'), findsOneWidget);
    expect(find.textContaining('geri alınamaz'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Artık kullanmıyorum');
    await tester.tap(find.text('Silme Talebi Oluştur'));
    await tester.pumpAndSettle();

    expect(sentReason, isNull);
    expect(find.text('Hesabımı Sil'), findsOneWidget);

    await tester.tap(find.text('Hesabımı Sil'));
    await tester.pump();

    expect(sentReason, 'Artık kullanmıyorum');
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    requestCompleter.complete(
      const AccountDeletion(status: AccountDeletionStatus.requested),
    );
    await tester.pumpAndSettle();

    expect(find.text('Talebin alındı'), findsOneWidget);
    expect(find.text('Silme Talebi Oluştur'), findsNothing);
  });

  testWidgets('açık iş engelini talep sonucunda görünür kılar', (tester) async {
    await pumpInApp(
      tester,
      _deletionView(
        request: ({reason}) async => const AccountDeletion(
          status: AccountDeletionStatus.requested,
          blockedReason: 'Devam eden işinizin tamamlanması bekleniyor.',
        ),
      ),
    );

    await tester.tap(find.text('Silme Talebi Oluştur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hesabımı Sil'));
    await tester.pumpAndSettle();

    expect(find.text('Talebin alındı'), findsOneWidget);
    expect(
      find.text('Devam eden işinizin tamamlanması bekleniyor.'),
      findsOneWidget,
    );
    expect(find.textContaining('engel kalktığında'), findsOneWidget);
  });

  testWidgets('sunucu engelini kullanıcıya gösterir ve yeniden denetir', (
    tester,
  ) async {
    var callCount = 0;

    await pumpInApp(
      tester,
      _deletionView(
        request: ({reason}) async {
          callCount++;
          throw const ApiException(
            message: 'Devam eden işiniz bulunduğu için talep alınamadı.',
            type: ApiErrorType.dataConflict,
          );
        },
      ),
    );

    await tester.tap(find.text('Silme Talebi Oluştur'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hesabımı Sil'));
    await tester.pumpAndSettle();

    expect(callCount, 1);
    expect(
      find.text('Devam eden işiniz bulunduğu için talep alınamadı.'),
      findsOneWidget,
    );
    expect(find.text('Silme Talebi Oluştur'), findsOneWidget);
  });

  testWidgets('açık ve koyu temada çizilir', (tester) async {
    for (final brightness in Brightness.values) {
      await pumpInApp(
        tester,
        _deletionView(
          request: ({reason}) async =>
              const AccountDeletion(status: AccountDeletionStatus.requested),
        ),
        brightness: brightness,
      );

      expect(tester.takeException(), isNull, reason: '$brightness patladı');
      expect(find.text('Hesap silme talebi'), findsOneWidget);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      '${brightness.name} tema: klavye açıkken düğme kaydırılarak klavyenin '
      'üstüne gelir, boş alana dokununca odak düşer',
      (tester) async {
        await pumpInApp(
          tester,
          _deletionView(
            request: ({reason}) async =>
                const AccountDeletion(status: AccountDeletionStatus.requested),
          ),
          brightness: brightness,
        );
        await showKeyboard(tester);

        await expectAboveKeyboard(tester, find.text('Silme Talebi Oluştur'));
        await expectTapOutsideDropsFocus(tester, find.byType(TextField));
      },
    );
  }
}

Widget _deletionView({required AccountDeletionRequest request}) {
  return ViewModelHost(
    create: (_) => AccountDeletionViewModel(request: request),
    builder: (context, viewModel) => AccountDeletionView(viewModel: viewModel),
  );
}
