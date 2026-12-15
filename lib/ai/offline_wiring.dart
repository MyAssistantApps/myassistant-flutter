import 'package:flutter/services.dart';

import '../core/log.dart';
import '../features/home/quick_app_store.dart';
import '../services/device_control_service.dart';
import '../services/notification_service.dart';
import 'brain.dart';
import 'offline_helper.dart';

/// Connects the offline helper (offline_helper.dart) to the phone: the same
/// native calls the assistant already uses for these actions, so nothing
/// here needs the internet or the server.
void installOfflineHelper() {
  const intent = MethodChannel('hari/intent');
  final helper = OfflineHelper(OfflineActions(
    openApp: (name) async {
      final pkg = await QuickAppStore.instance.pkgFor(name) ?? '';
      final opened = await intent.invokeMethod<String>('launchApp', {'name': name, 'pkg': pkg});
      return opened != null && opened.isNotEmpty;
    },
    openStore: (name) async {
      final pkg = await QuickAppStore.instance.pkgFor(name) ?? '';
      return await intent.invokeMethod<bool>('openStore', {'query': name, 'pkg': pkg}) == true;
    },
    addReminder: ReminderNotifications.instance.remind,
    setAlarm: (hour, minute) => _clock('android.intent.action.SET_ALARM', {
      'android.intent.extra.alarm.HOUR': hour,
      'android.intent.extra.alarm.MINUTES': minute,
      'android.intent.extra.alarm.SKIP_UI': true,
    }),
    setTimer: (length) => _clock('android.intent.action.SET_TIMER', {
      'android.intent.extra.alarm.LENGTH': length.inSeconds,
      'android.intent.extra.alarm.SKIP_UI': true,
    }),
    torch: DeviceControlService.instance.torch,
  ));
  AssistantBrain.offlineAnswer = helper.answer;
}

Future<bool> _clock(String action, Map<String, Object> extras) async {
  try {
    final res = await const MethodChannel('hari/intent')
        .invokeMethod<Map<Object?, Object?>>('clockIntent', {'action': action, 'extras': extras});
    return res?['ok'] == true;
  } catch (e) {
    AppLog.add('offline', 'clock failed: ${e.runtimeType}');
    return false;
  }
}
