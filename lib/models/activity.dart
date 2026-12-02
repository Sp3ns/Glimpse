class Activity {
  const Activity({this.viewed = const {}, this.saved = const {}, this.viewedAt = const {}});
  final Map<String, int> viewed, saved;
  final Map<String, DateTime> viewedAt;
  static const Activity empty = Activity();
}
