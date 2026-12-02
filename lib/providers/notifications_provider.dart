import 'dart:async';
import '../models/app_notification.dart';
import '../repositories/notification_repository.dart';
import 'user_scoped_notifier.dart';

class NotificationsProvider extends UserScopedNotifier {
  NotificationsProvider(this._repo);
  final NotificationRepository _repo;
  List<AppNotification> items = [];
  bool loading = false;
  String? error;
  StreamSubscription<List<AppNotification>>? _sub;

  int get unreadCount => items.where((n) => !n.read).length;

  @override
  void onUserChanged(String? uid) {
    _sub?.cancel();
    items = [];
    error = null;
    loading = uid != null;
    notifyListeners();
    if (uid == null) return;
    _sub = _repo.watch(uid).listen((l) {
      items = l;
      loading = false;
      error = null;
      notifyListeners();
    }, onError: (_) {
      loading = false;
      error = 'Could not load notifications.';
      notifyListeners();
    });
  }

  Future<void> markRead(String id) async {
    try {
      await _repo.markRead(uid!, id);
    } catch (_) {}
  }

  Future<void> markAllRead() async {
    try {
      await _repo.markAllRead(uid!);
    } catch (_) {}
  }

  Future<void> remove(String id) async {
    try {
      await _repo.delete(uid!, id);
    } catch (_) {}
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
