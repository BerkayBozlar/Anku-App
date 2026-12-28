/// `GET /api/clubs` öğesi.
class Club {
  const Club({
    required this.id,
    required this.name,
    this.description,
    this.socialMediaUrl,
    this.authorizedUserName,
    this.followerCount = 0,
    this.isFollowing = false,
  });

  factory Club.fromJson(Map<String, dynamic> json) {
    return Club(
      id: json['id'] as int,
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      socialMediaUrl: json['socialMediaUrl'] as String?,
      authorizedUserName: json['authorizedUserName'] as String?,
      followerCount: json['followerCount'] as int? ?? 0,
      isFollowing: json['isFollowing'] as bool? ?? false,
    );
  }

  final int id;
  final String name;
  final String? description;
  final String? socialMediaUrl;
  final String? authorizedUserName;
  final int followerCount;

  /// Giriş yapan öğrenci bu kulübü takip ediyor mu.
  final bool isFollowing;
}
