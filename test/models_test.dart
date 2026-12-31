import 'package:flutter_test/flutter_test.dart';

import 'package:wisata_paliko/data/models.dart';

void main() {
  test('spot uses cover media and nested region names', () {
    final spot = Spot.fromJson({
      'id': 'spot-1',
      'nama': 'Lembah Harau',
      'ringkasan_editorial': 'Tebing dan air terjun',
      'latitude': -0.1,
      'longitude': 100.6,
      'created_at': '2026-01-01T00:00:00Z',
      'kecamatan': {
        'nama': 'Harau',
        'kabupaten_kota': {'nama': 'Lima Puluh Kota'},
      },
      'kategori': {'nama': 'Alam & Air Terjun'},
      'users': {'nama': 'Rani', 'username': 'rani'},
      'media_spot': [
        {'url_media': 'https://example.test/other.jpg', 'is_cover': false},
        {'url_media': 'https://example.test/cover.jpg', 'is_cover': true},
      ],
    });

    expect(spot.id, 'spot-1');
    expect(spot.area, 'Kec. Harau, Lima Puluh Kota');
    expect(spot.category, 'Alam & Air Terjun');
    expect(spot.image, 'https://example.test/cover.jpg');
    expect(spot.creatorUsername, 'rani');
  });

  test('tip maps comment, author, and vote count independently of ratings', () {
    final tip = ExplorerTip.fromJson({
      'id': 'tip-1',
      'isi_tips': 'Datang pagi hari',
      'created_at': '2026-01-01T00:00:00Z',
      'users': {'nama': 'Rani'},
      'vote_tips': [
        {'count': 3},
      ],
    });

    expect(tip.authorName, 'Rani');
    expect(tip.content, 'Datang pagi hari');
    expect(tip.voteCount, 3);
  });

  test('spot rating summary maps aggregate and current user rating', () {
    final rating = SpotRatingSummary.fromJson({
      'average_rating': 4.25,
      'rating_count': 8,
      'my_rating': 5,
    });

    expect(rating.average, 4.25);
    expect(rating.count, 8);
    expect(rating.myRating, 5);
  });

  test('missing spot relations use safe display values', () {
    final spot = Spot.fromJson({'id': 'spot-2', 'nama': 'Ngalau'});

    expect(spot.area, 'Luak Limopuluah');
    expect(spot.category, 'Wisata');
    expect(spot.image, isEmpty);
    expect(spot.latitude, isNull);
  });

  test('spot reads creator details from the public profile relation', () {
    final spot = Spot.fromJson({
      'id': 'spot-5',
      'creator': {'nama': 'Rani', 'username': 'rani'},
    });

    expect(spot.creatorName, 'Rani');
    expect(spot.creatorUsername, 'rani');
  });

  test('story reads author details and creation time', () {
    final story = Story.fromJson({
      'id': 'story-1',
      'judul': 'Pagi di Harau',
      'created_at': '2026-01-01T00:00:00Z',
      'creator': {
        'nama': 'Rani',
        'foto_profil': 'https://example.test/rani.jpg',
      },
    });

    expect(story.creatorName, 'Rani');
    expect(story.creatorAvatar, 'https://example.test/rani.jpg');
    expect(story.createdAt, DateTime.utc(2026, 1, 1));
  });

  test('spot sorts photo and video media and picks a photo cover', () {
    final spot = Spot.fromJson({
      'id': 'spot-3',
      'media_spot': [
        {
          'url_media': 'https://example.test/second.mp4',
          'id_jenis_media': 2,
          'urutan': 2,
        },
        {
          'url_media': 'https://example.test/cover.jpg',
          'id_jenis_media': 1,
          'urutan': 1,
          'is_cover': true,
        },
        {
          'url_media': 'https://example.test/first.mp4',
          'id_jenis_media': 2,
          'urutan': 0,
        },
      ],
    });

    expect(spot.image, 'https://example.test/cover.jpg');
    expect(spot.media.map((item) => item.position), [0, 1, 2]);
    expect(spot.media.map((item) => item.isVideo), [true, false, true]);
  });

  test('video-only spot does not use a video URL as its image', () {
    final spot = Spot.fromJson({
      'id': 'spot-4',
      'media_spot': [
        {
          'url_media': 'https://example.test/clip.mp4',
          'id_jenis_media': 2,
          'urutan': 0,
          'is_cover': true,
        },
      ],
    });

    expect(spot.image, isEmpty);
    expect(spot.media.single.isVideo, isTrue);
  });
}
