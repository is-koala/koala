import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_gate_harness.dart';

void main() {
  registerChatPageGateTests(
    role: 'Çalışan sohbeti',
    currentUserId: 'user_me',
    isEmployer: false,
    expectedPaymentNote: 'Mesajlaşma, işveren ödemeyi tamamladığında açılır.',
    buildPage: employeeChatPage,
  );
}
