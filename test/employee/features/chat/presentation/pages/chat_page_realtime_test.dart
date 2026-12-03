import '../../../../../support/chat_page_host.dart';
import '../../../../../support/chat_page_realtime_harness.dart';

void main() {
  registerChatPageRealtimeTests(
    role: 'Çalışan sohbeti',
    currentUserId: 'worker_me',
    isEmployer: false,
    buildPage: employeeChatPage,
  );
}
