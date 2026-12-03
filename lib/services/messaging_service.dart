import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import '../core/app_keys.dart';
import '../repositories/user_repository.dart';

typedef NotificationOpener = void Function({required String type, String? postId, String? fromUid});

class MessagingService {
  MessagingService(this._users, {this.onOpen});
  final UserRepository _users;
  final NotificationOpener? onOpen;
  StreamSubscription<RemoteMessage>? _opened;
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
      _opened?.cancel();
      _opened = FirebaseMessaging.onMessageOpenedApp.listen(_handleOpen); // app in background
      final initial = await fm.getInitialMessage(); // app was closed
      if (initial != null) WidgetsBinding.instance.addPostFrameCallback((_) => _handleOpen(initial));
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

  void _handleOpen(RemoteMessage m) {
    final d = m.data;
    onOpen?.call(type: (d['type'] as String?) ?? '', postId: d['postId'] as String?, fromUid: d['fromUid'] as String?);
  }

  Future<void> clear(String? uid) async {
    _refresh?.cancel();
    _fg?.cancel();
    _opened?.cancel();
    _uid = null;
    if (uid == null) return;
    try {
      await _users.clearFcmToken(uid);
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
  }
}
