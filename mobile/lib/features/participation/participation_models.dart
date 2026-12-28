import '../events/event_models.dart';

/// API'deki başvuru durumları.
enum ParticipationStatus {
  pending('Pending', 'Bekliyor'),
  approved('Approved', 'Onaylandı'),
  rejected('Rejected', 'Reddedildi'),
  cancelled('Cancelled', 'Geri çekildi');

  const ParticipationStatus(this.apiName, this.label);

  final String apiName;
  final String label;

  static ParticipationStatus fromApi(String value) =>
      ParticipationStatus.values.firstWhere(
        (s) => s.apiName == value,
        orElse: () => throw FormatException('Bilinmeyen durum: $value'),
      );
}

/// Öğrencinin bir etkinliğe başvurusu.
class EventApplication {
  const EventApplication({
    required this.id,
    required this.eventId,
    required this.eventTitle,
    required this.clubName,
    required this.eventDate,
    required this.eventStatus,
    required this.status,
    required this.appliedAt,
    this.note,
    this.documentName,
  });

  factory EventApplication.fromJson(Map<String, dynamic> json) =>
      EventApplication(
        id: json['id'] as int,
        eventId: json['eventId'] as int,
        eventTitle: json['eventTitle'] as String,
        clubName: json['clubName'] as String,
        eventDate: DateTime.parse(json['eventDate'] as String).toUtc(),
        eventStatus: EventStatus.fromApi(json['eventStatus'] as String?),
        status: ParticipationStatus.fromApi(json['status'] as String),
        note: json['note'] as String?,
        documentName: json['documentName'] as String?,
        appliedAt: DateTime.parse(json['appliedAt'] as String).toUtc(),
      );

  final int id;
  final int eventId;
  final String eventTitle;
  final String clubName;
  final DateTime eventDate;
  final EventStatus eventStatus;
  final ParticipationStatus status;
  final String? note;
  final String? documentName;
  final DateTime appliedAt;

  bool get _isUpcoming => eventDate.isAfter(DateTime.now());

  bool get canWithdraw =>
      _isUpcoming &&
      (status == ParticipationStatus.pending ||
          status == ParticipationStatus.approved);

  /// Belge yalnız karar verilmeden önce değiştirilebilir.
  bool get canChangeDocument =>
      _isUpcoming &&
      eventStatus == EventStatus.published &&
      status == ParticipationStatus.pending;
}

/// `GET /api/events/{id}/participation`: kontenjan ve öğrencinin başvurusu.
class EventParticipation {
  const EventParticipation({
    required this.remaining,
    required this.canApply,
    this.message,
    this.application,
  });

  factory EventParticipation.fromJson(Map<String, dynamic> json) =>
      EventParticipation(
        remaining: json['remaining'] as int,
        canApply: json['canApply'] as bool,
        message: json['message'] as String?,
        application: json['application'] == null
            ? null
            : EventApplication.fromJson(
                json['application'] as Map<String, dynamic>,
              ),
      );

  final int remaining;
  final bool canApply;

  /// Başvurunun neden kapalı olduğu.
  final String? message;
  final EventApplication? application;
}
