import '../calendar/calendar_models.dart';

/// Hatırlatıcının bağlı olduğu takvim kaydının, kurulduğu andaki hâli.
class ReminderSource {
  const ReminderSource({
    required this.entryId,
    required this.academicYear,
    required this.term,
    required this.title,
    required this.startDate,
    required this.endDate,
  });

  factory ReminderSource.fromEntry(CalendarEntry entry) => ReminderSource(
    entryId: entry.id,
    academicYear: entry.academicYear,
    term: entry.term,
    title: entry.title,
    startDate: entry.startDate,
    endDate: entry.endDate,
  );

  factory ReminderSource.fromJson(Map<String, dynamic> json) => ReminderSource(
    entryId: json['entryId'] as int,
    academicYear: json['academicYear'] as String,
    term: CalendarTerm.fromApi(json['term'] as String?),
    title: json['title'] as String,
    startDate: DateTime.parse(json['startDate'] as String),
    endDate: DateTime.parse(json['endDate'] as String),
  );

  final int entryId;
  final String academicYear;
  final CalendarTerm term;
  final String title;
  final DateTime startDate;
  final DateTime endDate;

  bool hasDatesOf(CalendarEntry entry) =>
      startDate == entry.startDate && endDate == entry.endDate;

  Map<String, dynamic> toJson() => {
    'entryId': entryId,
    'academicYear': academicYear,
    'term': term.apiName,
    'title': title,
    'startDate': startDate.toIso8601String(),
    'endDate': endDate.toIso8601String(),
  };
}

/// Kişisel hatırlatıcı; yalnız bu cihazda saklanır.
class Reminder {
  const Reminder({
    required this.id,
    required this.title,
    required this.at,
    this.source,
    this.warning,
  });

  factory Reminder.fromJson(Map<String, dynamic> json) => Reminder(
    id: json['id'] as int,
    title: json['title'] as String,
    at: DateTime.parse(json['at'] as String),
    source: json['source'] == null
        ? null
        : ReminderSource.fromJson(json['source'] as Map<String, dynamic>),
    warning: json['warning'] as String?,
  );

  /// Aynı zamanda bildirim numarası.
  final int id;
  final String title;

  /// Kampüs duvar saati (`core/campus_time.dart`).
  final DateTime at;

  /// Takvimden kurulmadıysa `null`.
  final ReminderSource? source;

  /// Takvim kaydı sonradan değiştiyse kullanıcıya gösterilen uyarı.
  final String? warning;

  bool isPending(DateTime now) => at.isAfter(now);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'at': at.toIso8601String(),
    'source': ?source?.toJson(),
    'warning': ?warning,
  };
}
