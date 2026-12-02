import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/app_user.dart';

/// Base class for providers whose data belongs to ONE signed-in account.
/// When the account changes (login, logout, switching accounts) [onUserChanged] resets everything,
/// so Account B can never see Account A's state.
abstract class UserScopedNotifier extends ChangeNotifier {
  AppUser? _user;
  String? _boundUid;
  bool _disposed = false;

  AppUser? get user => _user;
  String? get uid => _user?.uid;

  void bindUser(AppUser? u) {
    _user = u;
    final newUid = u?.uid;
    if (newUid == _boundUid) {
      onUserUpdated(u);
      return;
    }
    _boundUid = newUid;
    // Deferred: bindUser is called from Provider.update during build.
    scheduleMicrotask(() {
      if (_disposed || _boundUid != newUid) return;
      onUserChanged(newUid);
    });
  }

  void onUserChanged(String? uid);
  void onUserUpdated(AppUser? u) {}

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
