/// Rules for changing an IGN (username).
///
/// A user may change their username at most once every [kUsernameChangeCooldown].
/// The countdown starts at the last successful change, not at account creation, so the
/// first change is always allowed. The same rule is enforced in Firestore Security Rules
/// (see firestore.rules), which use the server clock as the final authority.
const Duration kUsernameChangeCooldown = Duration(days: 14);

/// When the next change becomes possible, or null when the user never changed their IGN.
DateTime? usernameChangeAvailableAt(DateTime? lastChangedAt) =>
    lastChangedAt?.add(kUsernameChangeCooldown);

/// Time left before another change is allowed. Zero when a change is possible now.
Duration usernameChangeRemaining(DateTime? lastChangedAt, {DateTime? now}) {
  final at = usernameChangeAvailableAt(lastChangedAt);
  if (at == null) return Duration.zero;
  final left = at.difference(now ?? DateTime.now());
  return left.isNegative ? Duration.zero : left;
}

bool canChangeUsername(DateTime? lastChangedAt, {DateTime? now}) =>
    usernameChangeRemaining(lastChangedAt, now: now) == Duration.zero;

/// Short human-readable countdown, e.g. "13 days and 4 hours" or "12 min".
String formatUsernameCooldown(Duration d) {
  if (d <= Duration.zero) return 'available now';
  final days = d.inDays;
  final hours = d.inHours % 24;
  if (days > 0) {
    return '$days day${days == 1 ? '' : 's'}${hours > 0 ? ' and $hours hour${hours == 1 ? '' : 's'}' : ''}';
  }
  if (d.inHours > 0) {
    final minutes = d.inMinutes % 60;
    return '${d.inHours} hour${d.inHours == 1 ? '' : 's'}${minutes > 0 ? ' and $minutes min' : ''}';
  }
  final minutes = d.inMinutes < 1 ? 1 : d.inMinutes;
  return '$minutes min';
}

/// Normalizes typed input: trims and drops a leading "@".
String normalizeUsernameInput(String raw) => raw.trim().replaceFirst(RegExp(r'^@+'), '');
