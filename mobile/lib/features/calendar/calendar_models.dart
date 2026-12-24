import '../../core/campus_time.dart';

enum CalendarTerm {
  fall('Fall', 'Güz'),
  spring('Spring', 'Bahar'),
  yearRound('YearRound', 'Tüm yıl');

  const CalendarTerm(this.apiName, this.label);

  final String apiName;
  final String label;

  static CalendarTerm fromApi(String? value) => values.firstWhere(
    (term) => term.apiName == value,
    orElse: () => CalendarTerm.yearRound,
  );
}

/// `/api/academic-calendar` kaydı (docs/api-sozlesmesi.md, 6. hafta).
class CalendarEntry {
  const CalendarEntry({
    required this.id,
    required this.academicYear,
    required this.scope,
    required this.term,
    required this.title,
    required this.startDate,
    required this.endDate,
    this.description,
    this.sourceName = '',
    this.sourceUrl = '',
    this.retrievedAt,
    this.isManual = false,
  });

  factory CalendarEntry.fromJson(Map<String, dynamic> json) => CalendarEntry(
    id: json['id'] as int,
    academicYear: json['academicYear'] as String,
    scope: json['scope'] as String? ?? '',
    term: CalendarTerm.fromApi(json['term'] as String?),
    title: json['title'] as String,
    description: json['description'] as String?,
    startDate: dayOf(DateTime.parse(json['startDate'] as String)),
    endDate: dayOf(DateTime.parse(json['endDate'] as String)),
    sourceName: json['sourceName'] as String? ?? '',
    sourceUrl: json['sourceUrl'] as String? ?? '',
    retrievedAt: json['retrievedAt'] == null
        ? null
        : DateTime.parse(json['retrievedAt'] as String),
    isManual: json['isManual'] as bool? ?? false,
  );

  final int id;
  final String academicYear;

  /// Takvimin geçerli olduğu öğrenci grubu.
  final String scope;
  final CalendarTerm term;
  final String title;
  final String? description;

  /// Saat dilimsiz günler; iki uç da dahildir.
  final DateTime startDate;
  final DateTime endDate;
  final String sourceName;
  final String sourceUrl;
  final DateTime? retrievedAt;

  /// Yönetici elle ekledi veya düzeltti.
  final bool isManual;

  bool get isSingleDay => startDate == endDate;

  bool isPast(DateTime today) => endDate.isBefore(today);

  /// `Bugün`, `Devam ediyor`, `5 gün kaldı`; geçmiş kayıtlarda `Geçti`.
  String statusOn(DateTime today) {
    if (isPast(today)) return 'Geçti';
    final days = startDate.difference(today).inDays;
    if (days > 1) return '$days gün kaldı';
    if (days == 1) return 'Yarın';
    if (endDate == today) return isSingleDay ? 'Bugün' : 'Son gün';
    return days == 0 ? 'Bugün başlıyor' : 'Devam ediyor';
  }
}

/// Bir akademik yılın bütün kayıtları.
class AcademicCalendar {
  const AcademicCalendar({required this.academicYear, required this.entries});

  final String academicYear;
  final List<CalendarEntry> entries;
}
