import 'dart:convert';

import 'package:flutter/foundation.dart';

const int _jsonIsolateCharThreshold = 16 * 1024;
const int _jsonIsolateListThreshold = 200;

String _encodeJsonPretty(Object payload) {
  return const JsonEncoder.withIndent('  ').convert(payload);
}

dynamic _decodeJsonPayload(String raw) {
  return jsonDecode(raw);
}

/// 自适应 JSON 编码：小数据同步编码，大数据集自动移交后台 Isolate。
Future<String> encodeJsonSmart(
  Object payload, {
  int itemCountHint = 0,
}) {
  if (itemCountHint > _jsonIsolateListThreshold) {
    return compute(_encodeJsonPretty, payload);
  }
  return Future.value(_encodeJsonPretty(payload));
}

/// 自适应 JSON 解码：超阈值文本自动移交后台 Isolate 解析，避免阻塞 UI 线程。
Future<dynamic> decodeJsonSmart(String raw) {
  if (raw.length > _jsonIsolateCharThreshold) {
    return compute(_decodeJsonPayload, raw);
  }
  return Future.value(_decodeJsonPayload(raw));
}
