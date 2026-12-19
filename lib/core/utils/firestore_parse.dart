import 'package:cloud_firestore/cloud_firestore.dart';

/// Null-safe readers for Firestore documents.
///
/// Existing records can miss a field, or store it with a different name or type
/// (older app versions, interrupted writes, manual edits). One unexpected value
/// must never break a whole profile or post, so every reader falls back instead
/// of throwing a cast error.
String? readText(Object? v) => v is String ? v : null;

/// First non-empty string of [values] (trimmed), used for legacy field aliases.
String? readFirstText(List<Object?> values) {
  for (final v in values) {
    if (v is String && v.trim().isNotEmpty) return v.trim();
  }
  return null;
}

Map<String, dynamic> readMap(Object? v) =>
    v is Map ? v.map((k, value) => MapEntry(k.toString(), value)) : const <String, dynamic>{};

bool? readBool(Object? v) => v is bool ? v : null;

List<String> readStringList(Object? v) =>
    v is List ? v.whereType<String>().where((s) => s.isNotEmpty).toList() : const <String>[];

int? readInt(Object? v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

DateTime? readDate(Object? v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  return null;
}
