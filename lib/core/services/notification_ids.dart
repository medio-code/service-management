/// Dua ruang ID terpisah per reminder agar notifikasi tidak saling menimpa.
class NotificationIds {
  static int scheduled(int reminderId) => reminderId * 10 + 1;
  static int odometerAlert(int reminderId) => reminderId * 10 + 2;
}
