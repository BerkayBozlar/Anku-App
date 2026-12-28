enum NotificationType {
  newEvent('NewEvent', 'Yeni etkinlik'),
  applicationApproved('ApplicationApproved', 'Başvurunuz onaylandı'),
  applicationRejected('ApplicationRejected', 'Başvurunuz reddedildi'),
  eventCancelled('EventCancelled', 'Başvurduğunuz etkinlik iptal edildi'),
  announcement('Announcement', 'Yeni duyuru');

  const NotificationType(this.apiName, this.label);

  final String apiName;
  final String label;

  static NotificationType? tryParse(String? value) {
    for (final type in values) {
      if (type.apiName == value) return type;
    }
    return null;
  }
}

class AppNotification {
  const AppNotification({
    required this.type,
    required this.title,
    required this.source,
    required this.date,
    required this.isNew,
    this.eventId,
    this.announcementId,
  });

  /// Uygulamanın tanımadığı türde `null`.
  static AppNotification? tryFromJson(Map<String, dynamic> json) {
    final type = NotificationType.tryParse(json['type'] as String?);
    if (type == null) return null;
    return AppNotification(
      type: type,
      title: json['title'] as String,
      source: json['source'] as String? ?? '',
      date: DateTime.parse(json['date'] as String).toUtc(),
      isNew: json['isNew'] as bool? ?? false,
      eventId: json['eventId'] as int?,
      announcementId: json['announcementId'] as int?,
    );
  }

  final NotificationType type;
  final String title;

  /// Kulüp veya duyuru kaynağı.
  final String source;
  final DateTime date;
  final bool isNew;
  final int? eventId;
  final int? announcementId;
}

class NotificationFeed {
  const NotificationFeed({this.items = const [], this.unreadCount = 0});

  factory NotificationFeed.fromJson(Map<String, dynamic> json) =>
      NotificationFeed(
        items: [
          for (final item in json['items'] as List<dynamic>)
            ?AppNotification.tryFromJson(item as Map<String, dynamic>),
        ],
        unreadCount: json['unreadCount'] as int,
      );

  /// En yeni önce.
  final List<AppNotification> items;
  final int unreadCount;
}
