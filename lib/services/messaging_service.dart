import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../core/app_keys.dart';
import '../repositories/user_repository.dart';

class MessagingService {
  MessagingService(this._users);
  final UserRepository _users;
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _fg;
  String? _uid;

  Future<void> init(String uid) async {
    if (_uid == uid) return;
    _uid = uid;
    try {
      final fm = FirebaseMessaging.instance;
      final perm = await fm.requestPermission();
      if (perm.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await fm.getToken();
      if (token != null) await _users.setFcmToken(uid, token);
      _refresh?.cancel();
      _refresh = fm.onTokenRefresh.listen((t) => _users.setFcmToken(uid, t));
      _fg?.cancel();
      _fg = FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n != null) {
          messengerKey.currentState
            ?..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text('${n.title ?? ''}: ${n.body ?? ''}')));
        }
      });
    } catch (_) {/* push is optional; in-app notifications still work */}
  }

  Future<void> clear(String? uid) async {
    _refresh?.cancel();
    _fg?.cancel();
    _uid = null;
    if (uid == null) return;
    try {
      await _users.clearFcmToken(uid);
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}
