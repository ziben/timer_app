import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 跨 Tab 状态协调器，支持直接跳转至记录页并施加筛选条件。
class AppTabController extends ChangeNotifier {
  AppTabController({int initialIndex = 0}) : _currentIndex = initialIndex;

  int _currentIndex;
  String? _pendingFilterDate;
  String? _pendingFilterTag;
  int _filterEpoch = 0;

  int get currentIndex => _currentIndex;
  int get filterEpoch => _filterEpoch;

  void setIndex(int index) {
    if (index == _currentIndex || index < 0 || index > 3) return;
    _currentIndex = index;
    notifyListeners();
  }

  /// 跳转到记录页并请求筛选指定日期或标签。
  void jumpToRecords({String? date, String? tag}) {
    _pendingFilterDate = date;
    _pendingFilterTag = tag;
    _filterEpoch++;
    _currentIndex = 2;
    notifyListeners();
  }

  ({String? date, String? tag})? consumePendingFilter() {
    if (_pendingFilterDate == null && _pendingFilterTag == null) {
      return null;
    }
    final payload = (date: _pendingFilterDate, tag: _pendingFilterTag);
    _pendingFilterDate = null;
    _pendingFilterTag = null;
    return payload;
  }
}
