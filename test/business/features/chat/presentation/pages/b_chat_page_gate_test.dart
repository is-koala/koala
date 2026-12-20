import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_gate_harness.dart';

void main() {
  registerChatPageGateTests(
    role: 'İşveren sohbeti',
    currentUserId: 'employer_me',
    isEmployer: true,
    expectedPaymentNote: 'Ödemeyi tamamlayınca ekip sohbeti açılır.',
    buildPage: businessChatPage,
  );
}
