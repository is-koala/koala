import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

/// Kimlik bayrağı ve üyelikler testten, kalanı sabit işveren.
Map<String, dynamic> employerMeResponse({
  required bool identityVerified,
  List<Map<String, dynamic>> companies = const [],
}) {
  return {
    'success': true,
    'data': {
      'id': 'employer-1',
      'firstName': 'Ayşe',
      'lastName': 'İşveren',
      'email': 'ayse@example.com',
      'isEmployer': true,
      'identityVerified': identityVerified,
      'companies': companies,
    },
  };
}

/// Kimlik ekranının sahtesi: kullanıcıyı `UserRepository`'dan okuyan gerçek
/// ekran gibi `extra` almaz, başarıda `true` ile kapanır.
/// [identityVerifiedKey] başarıyı, geri ok vazgeçmeyi canlandırır.
GoRoute stubIdentityVerificationRoute({VoidCallback? onOpened}) {
  return GoRoute(
    path: '/identity-verification',
    pageBuilder: (context, state) {
      onOpened?.call();
      return MaterialPage<void>(
        key: state.pageKey,
        child: Scaffold(
          appBar: AppBar(title: const Text(identityStubTitle)),
          body: Center(
            child: ElevatedButton(
              key: identityVerifiedKey,
              onPressed: () => context.pop(true),
              child: const Text('Doğrulandı'),
            ),
          ),
        ),
      );
    },
  );
}

/// Sahte kimlik ekranının başlığı; "ekran açıldı" iddiası buna bakıyor.
const String identityStubTitle = 'Kimlik doğrulama ekranı';

/// Sahte kimlik ekranındaki "başarıyla doğrulandı" düğmesi.
const Key identityVerifiedKey = ValueKey('stub-identity-verified');
