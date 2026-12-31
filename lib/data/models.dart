typedef JsonMap = Map<String, dynamic>;

JsonMap? asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, value) => MapEntry('$key', value));
  return null;
}

String jsonString(Object? value, [String fallback = '']) =>
    value is String ? value : value?.toString() ?? fallback;

int? jsonInt(Object? value) =>
    value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');

enum AppRole { penjelajah, kurator, admin }

AppRole appRoleFromJson(JsonMap? json) {
  final name = jsonString(asJsonMap(json)?['nama']).toLowerCase();
  if (name == 'admin') return AppRole.admin;
  if (name == 'kurator') return AppRole.kurator;
  return AppRole.penjelajah;
}

class Spot {
  const Spot({
    required this.id,
    required this.creatorId,
    required this.name,
    required this.area,
    this.districtId,
    required this.category,
    required this.image,
    required this.description,
    required this.latitude,
    required this.longitude,
    required this.creatorName,
    required this.creatorUsername,
    required this.createdAt,
    this.media = const [],
    this.likeCount = 0,
    this.tipCount = 0,
    this.shareCount = 0,
    this.likedByMe = false,
  });

  final String id;
  final String creatorId;
  final String name;
  final String area;
  final int? districtId;
  final String category;
  final String image;
  final String description;
  final double? latitude;
  final double? longitude;
  final String creatorName;
  final String creatorUsername;
  final DateTime createdAt;
  final List<SpotMedia> media;
  final int likeCount;
  final int tipCount;
  final int shareCount;
  final bool likedByMe;

  factory Spot.fromJson(JsonMap json) {
    final district = asJsonMap(json['kecamatan']);
    final city = asJsonMap(district?['kabupaten_kota']);
    final category = asJsonMap(json['kategori']);
    final creator =
        asJsonMap(json['creator']) ??
        asJsonMap(json['public_profiles']) ??
        asJsonMap(json['users']);
    final media = json['media_spot'];
    final likeRows = json['spot_likes'];
    final tipRows = json['tips_warga'];
    final shareRows = json['spot_shares'];
    int relationCount(Object? value) {
      final rows = value is List ? value : const [];
      if (rows.isEmpty) return 0;
      final count = asJsonMap(rows.first)?['count'];
      return count is num ? count.toInt() : 0;
    }

    final mediaItems = media is List
        ? media
              .map(asJsonMap)
              .whereType<JsonMap>()
              .map(SpotMedia.fromJson)
              .toList()
        : <SpotMedia>[];
    mediaItems.sort((a, b) {
      final position = a.position.compareTo(b.position);
      if (position != 0) return position;
      if (a.isCover != b.isCover) return a.isCover ? -1 : 1;
      return a.url.compareTo(b.url);
    });
    final coverImages = mediaItems
        .where((item) => item.isCover && !item.isVideo)
        .toList();
    final images = mediaItems.where((item) => !item.isVideo).toList();
    final primaryMedia = coverImages.isNotEmpty
        ? coverImages.first
        : images.isNotEmpty
        ? images.first
        : null;
    final districtName = jsonString(district?['nama']);
    final cityName = jsonString(city?['nama']);
    final area = [
      if (districtName.isNotEmpty) 'Kec. $districtName',
      if (cityName.isNotEmpty) cityName,
    ].join(', ');

    return Spot(
      id: jsonString(json['id']),
      creatorId: jsonString(json['id_pembuat']),
      name: jsonString(json['nama'], 'Tempat wisata'),
      area: area.isEmpty ? 'Luak Limopuluah' : area,
      districtId: jsonInt(json['id_kecamatan']),
      category: jsonString(category?['nama'], 'Wisata'),
      image: primaryMedia?.url ?? '',
      description: jsonString(json['ringkasan_editorial']),
      latitude: _asDouble(json['latitude']),
      longitude: _asDouble(json['longitude']),
      creatorName: jsonString(creator?['nama'], 'Kontributor lokal'),
      creatorUsername: jsonString(creator?['username'], 'kontributor'),
      createdAt:
          DateTime.tryParse(jsonString(json['created_at'])) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      media: mediaItems,
      likeCount: relationCount(likeRows),
      tipCount: relationCount(tipRows),
      shareCount: relationCount(shareRows),
      likedByMe: json['liked_by_me'] == true,
    );
  }
}

class SpotMedia {
  const SpotMedia({
    required this.url,
    required this.position,
    required this.isVideo,
    required this.isCover,
  });

  final String url;
  final int position;
  final bool isVideo;
  final bool isCover;

  factory SpotMedia.fromJson(JsonMap json) {
    final url = jsonString(json['url_media']);
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    const videoExtensions = ['.mp4', '.mov', '.m4v', '.webm'];
    final mediaTypeId = jsonInt(json['id_jenis_media']);
    return SpotMedia(
      url: url,
      position: jsonInt(json['urutan']) ?? 0,
      isVideo:
          mediaTypeId == 2 ||
          videoExtensions.any((extension) => path.endsWith(extension)),
      isCover: json['is_cover'] == true,
    );
  }
}

class Story {
  const Story({
    required this.id,
    required this.spotId,
    required this.title,
    required this.image,
    required this.spotName,
    required this.creatorName,
    required this.creatorAvatar,
    required this.createdAt,
  });

  final String id;
  final String spotId;
  final String title;
  final String image;
  final String spotName;
  final String creatorName;
  final String creatorAvatar;
  final DateTime createdAt;

  factory Story.fromJson(JsonMap json) {
    final creator = asJsonMap(json['creator']);
    return Story(
      id: jsonString(json['id']),
      spotId: jsonString(json['id_spot']),
      title: jsonString(json['judul'], 'Cerita penjelajah'),
      image: jsonString(json['url_media']),
      spotName: jsonString(asJsonMap(json['spots'])?['nama']),
      creatorName: jsonString(creator?['nama'], 'Penjelajah'),
      creatorAvatar: jsonString(creator?['foto_profil']),
      createdAt:
          DateTime.tryParse(jsonString(json['created_at'])) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

class TravelCollection {
  const TravelCollection({
    required this.id,
    required this.title,
    required this.description,
    required this.coverImage,
    required this.duration,
    required this.isPublic,
    required this.spotCount,
  });

  final String id;
  final String title;
  final String description;
  final String coverImage;
  final String duration;
  final bool isPublic;
  final int spotCount;

  factory TravelCollection.fromJson(JsonMap json) {
    final details = json['detail_koleksi'];
    final detailRows = details is List ? details : const [];
    Object? count;
    if (detailRows.isNotEmpty) {
      count = asJsonMap(detailRows.first)?['count'];
    }
    return TravelCollection(
      id: jsonString(json['id']),
      title: jsonString(json['judul'], 'Koleksi'),
      description: jsonString(json['deskripsi']),
      coverImage: jsonString(json['url_sampul']),
      duration: jsonString(json['label_durasi']),
      isPublic: json['id_status_publikasi'] == 1,
      spotCount: count is num ? count.toInt() : 0,
    );
  }
}

class CollectionEntry {
  const CollectionEntry({
    required this.id,
    required this.position,
    required this.curatorNote,
    required this.spot,
  });

  final String id;
  final int position;
  final String curatorNote;
  final Spot spot;

  factory CollectionEntry.fromJson(JsonMap json) => CollectionEntry(
    id: jsonString(json['id']),
    position: (json['urutan'] as num?)?.toInt() ?? 0,
    curatorNote: jsonString(json['catatan_kurator']),
    spot: Spot.fromJson(asJsonMap(json['spots']) ?? const {}),
  );
}

class ExplorerTip {
  const ExplorerTip({
    required this.id,
    required this.authorName,
    required this.content,
    required this.createdAt,
    required this.voteCount,
  });

  final String id;
  final String authorName;
  final String content;
  final DateTime createdAt;
  final int voteCount;

  factory ExplorerTip.fromJson(JsonMap json) {
    final author = asJsonMap(json['users']);
    final votes = json['vote_tips'];
    final voteRows = votes is List ? votes : const [];
    Object? voteCount;
    if (voteRows.isNotEmpty) {
      voteCount = asJsonMap(voteRows.first)?['count'];
    }
    return ExplorerTip(
      id: jsonString(json['id']),
      authorName: jsonString(author?['nama'], 'Penjelajah lokal'),
      content: jsonString(json['isi_tips']),
      createdAt:
          DateTime.tryParse(jsonString(json['created_at'])) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      voteCount: voteCount is num ? voteCount.toInt() : 0,
    );
  }
}

class SpotRatingSummary {
  const SpotRatingSummary({
    required this.average,
    required this.count,
    required this.myRating,
  });

  final double average;
  final int count;
  final int? myRating;

  factory SpotRatingSummary.fromJson(JsonMap json) => SpotRatingSummary(
    average: _asDouble(json['average_rating']) ?? 0,
    count: jsonInt(json['rating_count']) ?? 0,
    myRating: jsonInt(json['my_rating']),
  );
}

double? _asDouble(Object? value) {
  if (value is num) return value.toDouble();
  return double.tryParse(jsonString(value));
}
