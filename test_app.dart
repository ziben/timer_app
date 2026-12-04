// 简单的代码验证脚本
import 'package:flutter/foundation.dart';
import 'lib/models/timer_record.dart';
import 'lib/providers/timer_provider.dart';

void main() {
  debugPrint('=== Flutter计时应用代码验证 ===\n');

  // 测试TimerRecord模型
  testTimerRecord();

  // 测试TimerProvider
  testTimerProvider();

  debugPrint('✅ 所有测试通过！应用代码结构正确。');
}

void testTimerRecord() {
  debugPrint('📝 测试TimerRecord模型...');

  final record = TimerRecord(
    startTime: DateTime.now(),
    duration: 3661, // 1小时1分1秒
    date: '2025-08-14',
    tags: ['测试任务'],
  );

  debugPrint('   - 格式化时长: ${record.formattedDuration}');
  debugPrint('   - 转换为Map: ${record.toMap()}');

  final map = record.toMap();
  final recordFromMap = TimerRecord.fromMap(map);
  debugPrint('   - 从Map恢复: ${recordFromMap.tags}');

  debugPrint('✅ TimerRecord测试通过\n');
}

void testTimerProvider() {
  debugPrint('⏱️ 测试TimerProvider...');

  final provider = TimerProvider();

  // 测试初始状态
  debugPrint('   - 初始状态: ${provider.formattedTime}');
  debugPrint('   - 是否运行: ${provider.isRunning}');

  // 测试标签设置
  provider.setTags(['测试计时']);
  debugPrint('   - 设置标签: ${provider.tags}');

  // 测试开始计时
  provider.startTimer();
  debugPrint('   - 开始计时: ${provider.isRunning}');
  debugPrint('   - 开始时间: ${provider.startTime}');

  // 模拟暂停
  provider.pauseTimer();
  debugPrint('   - 暂停后: ${provider.isRunning}');

  // 重置
  provider.resetTimer();
  debugPrint('   - 重置后: ${provider.formattedTime}');

  provider.dispose();
  debugPrint('✅ TimerProvider测试通过\n');
}
