import 'package:flutter_test/flutter_test.dart';
import 'package:koala/product/router/business_routes.dart';

import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_group_harness.dart';

void main() {
  registerChatPageGroupTests(
    role: 'İşveren sohbeti',
    currentUserId: 'employer_me',
    isEmployer: true,
    buildPage: businessChatPage,
    // İşveren kabuğu aday sayfasını açıyor; o sayfa kimliği yeterli buluyor.
    profileRoute: BusinessRoutes.userProfile,
    profileLocation: BusinessRoutes.userProfile,
    profileExtra: equals('user_other'),
  );
}
