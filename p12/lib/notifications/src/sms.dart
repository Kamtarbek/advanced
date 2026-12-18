import '../notifications.dart';

// Simulated: counts the SMS messages it would send and needs no network.
class SmsNotificationSender implements NotificationSender {
  int sent = 0;

  @override
  void sendConfirmation(Confirmation confirmation) => sent++;
}
