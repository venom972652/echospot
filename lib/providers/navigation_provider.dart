import 'package:flutter/foundation.dart';

/// Remembers which tab of the bottom navigation bar is open.
///
/// This is the smallest possible Provider example. Later phases add
/// AuthProvider, DiscoverProvider and StoryProvider next to this file.
class NavigationProvider extends ChangeNotifier {
  int _currentIndex = 0;

  int get currentIndex => _currentIndex;

  void selectTab(int index) {
    if (index == _currentIndex) {
      return;
    }
    _currentIndex = index;
    notifyListeners();
  }
}
