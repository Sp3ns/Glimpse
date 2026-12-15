import 'package:flutter/foundation.dart';

/// Which tab of the main shell is selected. Shared so other screens can navigate,
/// e.g. the upload page sends the user back to Home after a successful publish.
class ShellController extends ChangeNotifier {
  ShellController({int initialIndex = 0}) : _index = initialIndex;

  int _index;
  int get index => _index;

  /// Tab indexes: 0 Home, 1 Discover, 2 Upload, 3 Collections, 4 Profile.
  static const int home = 0, discover = 1, upload = 2, collections = 3, profile = 4;

  void select(int i) {
    if (i == _index) return;
    _index = i;
    notifyListeners();
  }
}
