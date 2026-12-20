import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:koala/employee/features/auth/services/user_service.dart';
import 'package:koala/employee/features/profile/repositories/user_repository.dart';
import 'package:koala/employee/features/settings/repositories/identity_review_repository.dart';
import 'package:koala/employee/features/settings/services/identity_document_service.dart';
import 'package:koala/product/features/account/presentation/viewmodels/account_info_viewmodel.dart';
import 'package:koala/product/utils/result.dart';

import '../../../../../support/fake_api.dart';

const _unsupportedMessage = 'Yalnızca PNG veya JPG yükleyebilirsiniz';

AccountInfoViewModel _viewModel(FakeApi api) {
  return AccountInfoViewModel(
    users: UserRepository(userService: UserService.withClient(api.client)),
    identityReview: IdentityReviewRepository(
      service: IdentityDocumentService.withClient(api.client),
    ),
  );
}

File _tempImage(String name) {
  final file = File('${Directory.systemTemp.path}/$name')
    ..writeAsBytesSync(const [1, 2, 3]);
  addTearDown(() {
    if (file.existsSync()) file.deleteSync();
  });
  return file;
}

void main() {
  group('Profil fotoğrafı biçimi (is-koala/koala#222)', () {
    test('WebP seçilince istek atılmadan uyarı döner', () async {
      final api = FakeApi(
        handler: (_) => const FakeApiResponse(statusCode: 200, body: {}),
      );
      final viewModel = _viewModel(api);
      addTearDown(viewModel.dispose);

      final result = await viewModel.uploadProfilePicture(
        _tempImage('koala-avatar.webp').path,
      );

      expect(result.errorOrNull?.message, _unsupportedMessage);
      expect(api.requests, isEmpty);
    });

    test('sunucu STORAGE_UNSUPPORTED_TYPE derse aynı uyarı döner', () async {
      final api = FakeApi(
        handler: (_) => const FakeApiResponse(
          statusCode: 400,
          body: {
            'success': false,
            'message': 'Unsupported type',
            'errorCode': 'STORAGE_UNSUPPORTED_TYPE',
          },
        ),
      );
      final viewModel = _viewModel(api);
      addTearDown(viewModel.dispose);

      final result = await viewModel.uploadProfilePicture(
        _tempImage('koala-avatar.jpg').path,
      );

      expect(result, isA<Failure<void>>());
      expect(result.errorOrNull?.message, _unsupportedMessage);
      expect(api.requests.map((request) => request.method), ['PUT']);
    });
  });
}
