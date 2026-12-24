import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reminder_models.dart';

/// Hatırlatıcıları cihazda JSON listesi olarak tutar.
class ReminderStorage {
  static const _key = 'reminders';

  Future<List<Reminder>> read() async {
    final raw = await SharedPreferencesAsync().getString(_key);
    if (raw == null) return const [];
    try {
      return [
        for (final item in jsonDecode(raw) as List<dynamic>)
          Reminder.fromJson(item as Map<String, dynamic>),
      ];
    } on Object {
      // Bozuk kayıt uygulamayı kilitlemesin
      return const [];
    }
  }

  Future<void> write(List<Reminder> reminders) =>
      SharedPreferencesAsync().setString(_key, jsonEncode(reminders));
}

final reminderStorageProvider = Provider<ReminderStorage>(
  (ref) => ReminderStorage(),
);
