import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart' as camera;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:motion/motion.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'auth/auth_gate.dart';
import 'data/explorer_repository.dart';
import 'data/models.dart';
import 'pages/admin_workflow_pages.dart';
import 'pages/role_pages.dart';
import 'widgets/motion_card.dart';
import 'widgets/lenis_scroll.dart';
import 'widgets/brand_wordmark.dart';
import 'widgets/swipe_actions_card.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _configureAndroidPhotoPicker();
  const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://vuycmgoxepxwxemkiwpt.supabase.co',
  );
  const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  const supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: 'sb_publishable_MzTtp6VZWJfn2A8xGopEVA_g08cCl9F',
  );
  final supabaseKey = supabasePublishableKey.isNotEmpty
      ? supabasePublishableKey
      : supabaseAnonKey;
  final configured = supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
  final preferences = await SharedPreferences.getInstance();
  final savedTheme = preferences.getString('app_theme_mode');
  final initialThemeMode = switch (savedTheme) {
    'dark' => ThemeMode.dark,
    'light' => ThemeMode.light,
    _ => ThemeMode.light,
  };
  runApp(
    LuakExplorerApp(
      configured: configured,
      preferences: preferences,
      initialThemeMode: initialThemeMode,
      initializeBackend: () async {
        if (configured) {
          await Supabase.initialize(
            url: supabaseUrl,
            publishableKey: supabaseKey,
          );
        }
      },
    ),
  );
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_initializeMotion());
  });
}

Future<void> _initializeMotion() async {
  try {
    await Motion.instance.initialize();
  } catch (error, stackTrace) {
    debugPrint('Motion initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}

const _forest = Color(0xFF174A35);
const _leaf = Color(0xFF34745A);
const _clay = Color(0xFFB78B55);
const _ink = Color(0xFF1C241F);
const _muted = Color(0xFF5C665F);
const _paper = Color(0xFFF5F4EE);
const _night = Color(0xFF0F1511);
const _nightSurface = Color(0xFF18211B);
const _nightRaised = Color(0xFF202B23);
const _nightSage = Color(0xFFA8D89A);
const _nightEucalyptus = Color(0xFF8FBEA8);
const _nightMint = Color(0xFF84D3C0);
const _nightOutline = Color(0xFF2A362D);

void _configureAndroidPhotoPicker() {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final platform = ImagePickerPlatform.instance;
  if (platform is! ImagePickerAndroid) {
    throw StateError('Implementasi Android Photo Picker tidak tersedia.');
  }
  platform.useAndroidPhotoPicker = true;
}

bool _isVideoFileName(String fileName) {
  final extension = fileName.toLowerCase().split('.').last;
  return const {'mp4', 'mov', 'm4v', 'webm'}.contains(extension);
}

class SelectedSpotMedia {
  const SelectedSpotMedia({
    required this.name,
    required this.readAsBytes,
    required this.isVideo,
    required this.contentType,
    this.sizeBytes,
  });

  final String name;
  final Future<Uint8List> Function() readAsBytes;
  final bool isVideo;
  final String contentType;
  final int? sizeBytes;

  factory SelectedSpotMedia.fromPlatformFile(PlatformFile file) =>
      SelectedSpotMedia(
        name: file.name,
        readAsBytes: file.readAsBytes,
        isVideo: _isVideoFileName(file.name),
        contentType: _mediaContentType(file.name),
        sizeBytes: file.lengthSync(),
      );

  factory SelectedSpotMedia.fromXFile(XFile file, {String? mimeTypeOverride}) {
    final suppliedContentType = (mimeTypeOverride ?? file.mimeType ?? '')
        .split(';')
        .first;
    final contentType = suppliedContentType.isEmpty
        ? _mediaContentType(file.name)
        : suppliedContentType;
    final hasExtension = file.name.contains('.');
    final name = hasExtension
        ? file.name
        : '${file.name}.${_mediaExtensionForContentType(contentType)}';
    return SelectedSpotMedia(
      name: name,
      readAsBytes: file.readAsBytes,
      isVideo: contentType.startsWith('video/') || _isVideoFileName(name),
      contentType: contentType,
    );
  }
}

String _mediaExtensionForContentType(String contentType) =>
    switch (contentType.toLowerCase()) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      'image/heic' => 'heic',
      'image/heif' => 'heif',
      'video/mp4' => 'mp4',
      'video/quicktime' => 'mov',
      'video/webm' => 'webm',
      _ => 'jpg',
    };

String _mediaContentType(String fileName) {
  final extension = fileName.toLowerCase().split('.').last;
  return switch (extension) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
    'gif' => 'image/gif',
    'heic' => 'image/heic',
    'heif' => 'image/heif',
    'mp4' || 'm4v' => 'video/mp4',
    'mov' => 'video/quicktime',
    'webm' => 'video/webm',
    _ => 'application/octet-stream',
  };
}

Future<SelectedSpotMedia?> _openSpotCamera(
  BuildContext context, {
  required bool recordVideo,
}) async {
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    final picker = ImagePicker();
    final file = recordVideo
        ? await picker.pickVideo(source: ImageSource.camera)
        : await picker.pickImage(source: ImageSource.camera);
    if (file == null) return null;
    return SelectedSpotMedia.fromXFile(
      file,
      mimeTypeOverride: recordVideo ? null : 'image/jpeg',
    );
  }

  final navigator = Navigator.of(context);
  final cameras = await camera.availableCameras();
  if (!navigator.mounted) return null;
  if (cameras.isEmpty) {
    throw camera.CameraException(
      'noCamera',
      'Perangkat ini tidak memiliki kamera yang tersedia.',
    );
  }
  return navigator.push<SelectedSpotMedia>(
    MaterialPageRoute<SelectedSpotMedia>(
      builder: (_) =>
          _SpotCameraCapturePage(cameras: cameras, recordVideo: recordVideo),
    ),
  );
}

Future<void> _openGoogleMaps(BuildContext context, Spot spot) async {
  final latitude = spot.latitude;
  final longitude = spot.longitude;
  final query = latitude != null && longitude != null
      ? '$latitude,$longitude'
      : '${spot.name}, ${spot.area}, Sumatera Barat';
  final uri = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': query,
  });
  if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
      context.mounted) {
    _showMessage(context, 'Google Maps tidak dapat dibuka.');
  }
}

({double latitude, double longitude})? _coordinatesFromMapsLink(String value) {
  final text = Uri.decodeFull(value.trim());
  if (text.isEmpty) return null;
  final patterns = [
    RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)'),
    RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)'),
    RegExp(
      r'(?:[?&](?:q|query|ll)=|/search/)(-?\d+(?:\.\d+)?)[,;]\s*(-?\d+(?:\.\d+)?)',
      caseSensitive: false,
    ),
    RegExp(r'(-?\d{1,2}(?:\.\d+)?)\s*[,;]\s*(-?\d{1,3}(?:\.\d+)?)'),
  ];
  for (final pattern in patterns) {
    final match = pattern.firstMatch(text);
    if (match != null) {
      final latitude = double.tryParse(match.group(1)!);
      final longitude = double.tryParse(match.group(2)!);
      if (latitude != null &&
          longitude != null &&
          latitude >= -90 &&
          latitude <= 90 &&
          longitude >= -180 &&
          longitude <= 180) {
        return (latitude: latitude, longitude: longitude);
      }
    }
  }
  return null;
}

Future<({double latitude, double longitude})?> _resolveMapsLink(
  String value,
) async {
  final local = _coordinatesFromMapsLink(value);
  if (local != null) return local;
  if (!value.trim().contains('maps.app.goo.gl') &&
      !value.trim().contains('goo.gl')) {
    return null;
  }
  try {
    final response = await Supabase.instance.client.functions.invoke(
      'resolve-maps-link',
      body: {'url': value.trim()},
    );
    final data = asJsonMap(response.data);
    final latitude = (data?['latitude'] as num?)?.toDouble();
    final longitude = (data?['longitude'] as num?)?.toDouble();
    if (latitude != null && longitude != null) {
      return (latitude: latitude, longitude: longitude);
    }
  } on Exception {
    // Pengguna tetap bisa memakai input koordinat manual.
  }
  return null;
}

Future<({double latitude, double longitude})?> _pickSpotCoordinates(
  BuildContext context, {
  double? initialLatitude,
  double? initialLongitude,
}) {
  const defaultCenter = LatLng(-0.2299, 100.6320);
  final hasInitialPoint =
      initialLatitude != null && initialLongitude != null;
  final initialPoint =
      initialLatitude != null && initialLongitude != null
      ? LatLng(initialLatitude, initialLongitude)
      : defaultCenter;
  LatLng? selectedPoint = hasInitialPoint ? initialPoint : null;

  return showDialog<({double latitude, double longitude})>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: const Text('Pilih lokasi di peta'),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 360,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: FlutterMap(
                    options: MapOptions(
                      initialCenter: initialPoint,
                      initialZoom: hasInitialPoint ? 15 : 10.5,
                      onTap: (_, point) =>
                          setDialogState(() => selectedPoint = point),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        maxZoom: 19,
                        userAgentPackageName: 'com.luakexplorer.wisata_paliko',
                      ),
                      if (selectedPoint != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: selectedPoint!,
                              width: 42,
                              height: 46,
                              alignment: Alignment.topCenter,
                              child: const Icon(
                                Icons.location_pin,
                                color: _forest,
                                size: 42,
                              ),
                            ),
                          ],
                        ),
                      const RichAttributionWidget(
                        alignment: AttributionAlignment.bottomRight,
                        attributions: [
                          TextSourceAttribution('© OpenStreetMap contributors'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    selectedPoint == null
                        ? Icons.touch_app_outlined
                        : Icons.check_circle_outline,
                    color: Theme.of(context).colorScheme.primary,
                    size: 19,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      selectedPoint == null
                          ? 'Ketuk peta untuk meletakkan penanda lokasi.'
                          : 'Titik terpilih: ${selectedPoint!.latitude.toStringAsFixed(5)}, ${selectedPoint!.longitude.toStringAsFixed(5)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            onPressed: selectedPoint == null
                ? null
                : () => Navigator.pop(
                    dialogContext,
                    (
                      latitude: selectedPoint!.latitude,
                      longitude: selectedPoint!.longitude,
                    ),
                  ),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Gunakan lokasi'),
          ),
        ],
      ),
    ),
  );
}

Future<void> _shareSpot(
  BuildContext context,
  Spot spot, {
  ExplorerRepository? repository,
}) async {
  final mapsQuery = spot.latitude != null && spot.longitude != null
      ? '${spot.latitude},${spot.longitude}'
      : '${spot.name}, ${spot.area}, Sumatera Barat';
  final mapsUrl = Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': mapsQuery,
  });
  final description = spot.description.trim();
  try {
    await repository?.recordSpotShare(spot.id);
    await SharePlus.instance.share(
      ShareParams(
        title: spot.name,
        text: [
          'Yuk, jelajahi ${spot.name}!',
          if (description.isNotEmpty) ...['', description],
          '',
          '📍 ${spot.area}',
          '🗺️ Lihat lokasinya: $mapsUrl',
          '',
          'Ajak temanmu, pilih tanggalnya, dan rasakan serunya menjelajahi Luak Limopuluah!',
          'Jangan lupa Like konten ini, ya!',
          'Unduh aplikasi Luak Explorer untuk menemukan lebih banyak destinasi seru!',
        ].join('\n'),
      ),
    );
  } on Exception catch (error) {
    if (context.mounted) _showMessage(context, 'Gagal membagikan spot: $error');
  }
}

Future<void> _openStoryViewer(
  BuildContext context,
  Story story,
  List<Story> stories,
  ExplorerRepository repository,
) async {
  final canRecordViews = Supabase.instance.client.auth.currentUser != null;
  if (canRecordViews) {
    try {
      await repository.recordStoryView(story.id);
    } on Exception {
      // Gagal mencatat view tidak boleh menghalangi pengguna melihat cerita.
    }
  }
  if (!context.mounted) return;
  final storyIndex = stories.indexWhere((item) => item.id == story.id);
  final storyQueue = storyIndex < 0 ? [...stories, story] : stories;
  final initialIndex = storyIndex < 0 ? storyQueue.length - 1 : storyIndex;
  await showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.94),
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (dialogContext, animation, secondaryAnimation) =>
        _InstagramStoryViewer(
          stories: storyQueue,
          initialIndex: initialIndex,
          repository: repository,
          recordViews: canRecordViews,
        ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _InstagramStoryViewer extends StatefulWidget {
  const _InstagramStoryViewer({
    required this.stories,
    required this.initialIndex,
    required this.repository,
    required this.recordViews,
  });

  final List<Story> stories;
  final int initialIndex;
  final ExplorerRepository repository;
  final bool recordViews;

  @override
  State<_InstagramStoryViewer> createState() => _InstagramStoryViewerState();
}

class _InstagramStoryViewerState extends State<_InstagramStoryViewer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _progress;
  late int _index;
  final Set<String> _recordedStoryIds = {};
  bool _paused = false;

  Story get _story => widget.stories[_index];

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex < 0 ? 0 : widget.initialIndex;
    _recordedStoryIds.add(_story.id);
    _progress = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..addStatusListener(_onProgressStatus);
    _progress.forward();
  }

  @override
  void dispose() {
    _progress
      ..removeStatusListener(_onProgressStatus)
      ..dispose();
    super.dispose();
  }

  void _onProgressStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) _showNextStory();
  }

  void _showNextStory() {
    if (_index >= widget.stories.length - 1) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _index++;
      _paused = false;
    });
    _progress.forward(from: 0);
    _recordCurrentStory();
  }

  void _showPreviousStory() {
    if (_index == 0) {
      _progress.forward(from: 0);
      return;
    }
    setState(() {
      _index--;
      _paused = false;
    });
    _progress.forward(from: 0);
    _recordCurrentStory();
  }

  void _recordCurrentStory() {
    if (!widget.recordViews) return;
    if (!_recordedStoryIds.add(_story.id)) return;
    unawaited(_recordStoryView(_story.id));
  }

  Future<void> _recordStoryView(String storyId) async {
    try {
      await widget.repository.recordStoryView(storyId);
    } on Exception {
      // Recording a view must not interrupt the story.
    }
  }

  void _pauseStory() {
    if (_paused) return;
    setState(() => _paused = true);
    _progress.stop();
  }

  void _resumeStory() {
    if (!_paused) return;
    setState(() => _paused = false);
    _progress.forward();
  }

  @override
  Widget build(BuildContext context) {
    final viewPadding = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          final width = compact
              ? constraints.maxWidth
              : math.min(constraints.maxWidth, 480.0);
          final height = compact
              ? constraints.maxHeight
              : math.min(constraints.maxHeight, 860.0);
          return Center(
            child: SizedBox(
              width: width,
              height: height,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(compact ? 0 : 26),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 280),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 1.025,
                            end: 1,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: Image.network(
                        _story.image,
                        key: ValueKey(_story.id),
                        fit: BoxFit.cover,
                        width: width,
                        height: height,
                        loadingBuilder: (context, child, progress) =>
                            progress == null
                            ? child
                            : const ColoredBox(
                                color: Color(0xFF151B17),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                              ),
                        errorBuilder: (context, error, stackTrace) =>
                            const ColoredBox(
                              color: Color(0xFF151B17),
                              child: Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  color: Colors.white70,
                                  size: 48,
                                ),
                              ),
                            ),
                      ),
                    ),
                    const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Color(0xB8000000),
                              Colors.transparent,
                              Color(0xD9000000),
                            ],
                            stops: [0, 0.43, 1],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: viewPadding.top + 10,
                      left: 14,
                      right: 14,
                      child: Column(
                        children: [
                          AnimatedBuilder(
                            animation: _progress,
                            builder: (context, child) => Row(
                              children: List.generate(widget.stories.length, (
                                index,
                              ) {
                                final value = index < _index
                                    ? 1.0
                                    : index == _index
                                    ? _progress.value
                                    : 0.0;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2,
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value: value,
                                        minHeight: 3,
                                        backgroundColor: Colors.white38,
                                        valueColor:
                                            const AlwaysStoppedAnimation(
                                              Colors.white,
                                            ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    colors: [_clay, Color(0xFFD8B77A), _leaf],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: const CircleAvatar(
                                  backgroundColor: Color(0xFF18211B),
                                  child: Icon(
                                    Icons.auto_stories_rounded,
                                    color: Colors.white,
                                    size: 19,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _story.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _story.spotName.isEmpty
                                          ? 'Cerita penjelajah'
                                          : _story.spotName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: _paused ? _resumeStory : _pauseStory,
                                tooltip: _paused ? 'Lanjutkan' : 'Jeda cerita',
                                color: Colors.white,
                                icon: Icon(
                                  _paused
                                      ? Icons.play_arrow_rounded
                                      : Icons.pause_rounded,
                                ),
                              ),
                              IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                tooltip: 'Tutup cerita',
                                color: Colors.white,
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: viewPadding.top + 76,
                      left: 0,
                      right: 0,
                      bottom: viewPadding.bottom + 82,
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _showPreviousStory,
                              onLongPressStart: (_) => _pauseStory(),
                              onLongPressEnd: (_) => _resumeStory(),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: _showNextStory,
                              onLongPressStart: (_) => _pauseStory(),
                              onLongPressEnd: (_) => _resumeStory(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 18,
                      right: 18,
                      bottom: viewPadding.bottom + 20,
                      child: IgnorePointer(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.32),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.2),
                                ),
                              ),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                child: Text(
                                  'Cerita pengguna · tayang 24 jam',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Ketuk kanan untuk lanjut · tahan untuk jeda',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    required this.configured,
    required this.onThemeModeChanged,
    required this.initializeBackend,
    super.key,
  });

  final bool configured;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Future<void> Function() initializeBackend;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _reveal;
  late final Animation<double> _scale;
  late final Animation<double> _logoRotation;
  late final Animation<double> _brandFade;
  late final Animation<Offset> _brandOffset;
  late final Animation<double> _taglineFade;
  late final Animation<Offset> _taglineOffset;
  late final Animation<double> _loadingFade;
  late final Animation<Offset> _loadingOffset;
  Timer? _timer;
  bool _opening = false;
  Object? _startupError;
  late final Future<void> _startup;

  @override
  void initState() {
    super.initState();
    _startup = widget.initializeBackend();
    unawaited(
      _startup.then<void>(
        (_) {},
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Backend initialization failed: $error');
          debugPrintStack(stackTrace: stackTrace);
        },
      ),
    );
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..forward();
    _fade = Tween<double>(begin: 0.82, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.4, curve: Curves.easeOutCubic),
      ),
    );
    _reveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0, 0.48, curve: Curves.easeOutCubic),
    );
    _scale = Tween<double>(begin: 0.72, end: 1).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.46, curve: Curves.easeOutBack),
      ),
    );
    _logoRotation = Tween<double>(begin: -0.02, end: 0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0, 0.42, curve: Curves.easeOutCubic),
      ),
    );
    _brandFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.48, 0.68, curve: Curves.easeOutCubic),
    );
    _brandOffset = Tween<Offset>(begin: const Offset(0, 0.28), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.48, 0.68, curve: Curves.easeOutCubic),
          ),
        );
    _taglineFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.64, 0.82, curve: Curves.easeOutCubic),
    );
    _taglineOffset =
        Tween<Offset>(begin: const Offset(0, 0.16), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.64, 0.82, curve: Curves.easeOutCubic),
          ),
        );
    _loadingFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.78, 0.94, curve: Curves.easeOutCubic),
    );
    _loadingOffset =
        Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.78, 0.94, curve: Curves.easeOutCubic),
          ),
        );
    _timer = Timer(const Duration(milliseconds: 3400), _openApp);
  }

  Future<void> _openApp() async {
    if (!mounted || _opening) return;
    _opening = true;
    _timer?.cancel();
    try {
      await _startup;
    } catch (error) {
      if (!mounted) return;
      setState(() => _startupError = error);
      _opening = false;
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => SupabaseAuthGate(
          configured: widget.configured,
          authenticatedBuilder: (context) =>
              ExplorerShell(onThemeModeChanged: widget.onThemeModeChanged),
          guestBuilder: (context) => ExplorerShell(
            onThemeModeChanged: widget.onThemeModeChanged,
            isGuest: true,
          ),
        ),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.035),
                end: Offset.zero,
              ).animate(curved),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.985, end: 1).animate(curved),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF07170E),
    body: AnimatedBuilder(
      animation: _reveal,
      builder: (context, child) => ClipPath(
        clipper: _SplashRevealClipper(progress: _reveal.value),
        child: child,
      ),
      child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF0B2418),
            Color(0xFF123D28),
            Color(0xFF1D6540),
            Color(0xFF3E8050),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomCenter,
        ),
      ),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _openApp,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _SplashBackdropPainter()),
            Center(
              child: FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _scale,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RotationTransition(
                        turns: _logoRotation,
                        child: Container(
                          width: 116,
                          height: 116,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.42),
                              width: 1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF06170E)
                                    .withValues(alpha: 0.26),
                                blurRadius: 32,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: Image.asset(
                              'assets/luak_explorer_icon.jpg',
                              fit: BoxFit.cover,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FadeTransition(
                        opacity: _brandFade,
                        child: SlideTransition(
                          position: _brandOffset,
                          child: const BrandWordmark(
                            text: 'LUAK EXPLORER',
                            fontSize: 23,
                            letterSpacing: 1.2,
                            onDarkSurface: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FadeTransition(
                        opacity: _taglineFade,
                        child: SlideTransition(
                          position: _taglineOffset,
                          child: const Text(
                            'Temukan cerita di setiap perjalanan',
                            style: TextStyle(
                              color: Color(0xFFD9EADB),
                              fontSize: 12,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FadeTransition(
                        opacity: _loadingFade,
                        child: SlideTransition(
                          position: _loadingOffset,
                          child: _startupError == null
                              ? const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.8,
                                    color: Color(0xFFB5D8A8),
                                  ),
                                )
                              : const Text(
                                  'Layanan gagal disiapkan. Periksa koneksi, lalu buka ulang aplikasi.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Color(0xFFFFD8C8),
                                    fontSize: 11,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    ),
  );
}

class _SplashRevealClipper extends CustomClipper<ui.Path> {
  const _SplashRevealClipper({required this.progress});

  final double progress;

  @override
  ui.Path getClip(Size size) {
    final center = Offset(size.width / 2, size.height / 2 - 58);
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    var maxRadius = 0.0;
    for (final corner in corners) {
      maxRadius = math.max(maxRadius, (corner - center).distance);
    }
    final radius = 58 + (maxRadius + 1 - 58) * progress;
    return ui.Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(covariant _SplashRevealClipper oldClipper) =>
      oldClipper.progress != progress;
}

class _SplashBackdropPainter extends CustomPainter {
  const _SplashBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;
    final compassCenter = Offset(width * 0.84, height * 0.2);
    final compassRadius = math.min(width * 0.16, 76.0).toDouble();
    final compassPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.075)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(compassCenter, compassRadius, compassPaint);
    canvas.drawCircle(compassCenter, compassRadius * 0.82, compassPaint);
    for (var tick = 0; tick < 16; tick++) {
      final angle = tick * math.pi / 8;
      final outer = compassRadius * (tick.isEven ? 0.94 : 0.98);
      final inner = compassRadius * (tick.isEven ? 0.82 : 0.88);
      canvas.drawLine(
        compassCenter +
            Offset(math.cos(angle) * inner, math.sin(angle) * inner),
        compassCenter +
            Offset(math.cos(angle) * outer, math.sin(angle) * outer),
        compassPaint,
      );
    }

    final farHill = ui.Path()
      ..moveTo(0, height * 0.79)
      ..quadraticBezierTo(
        width * 0.2,
        height * 0.68,
        width * 0.39,
        height * 0.8,
      )
      ..quadraticBezierTo(
        width * 0.61,
        height * 0.9,
        width * 0.79,
        height * 0.74,
      )
      ..quadraticBezierTo(width * 0.92, height * 0.65, width, height * 0.73)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    canvas.drawPath(
      farHill,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x332B6945), Color(0x773D8051)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );

    final nearHill = ui.Path()
      ..moveTo(0, height * 0.9)
      ..quadraticBezierTo(
        width * 0.24,
        height * 0.78,
        width * 0.45,
        height * 0.89,
      )
      ..quadraticBezierTo(width * 0.76, height * 1.02, width, height * 0.84)
      ..lineTo(width, height)
      ..lineTo(0, height)
      ..close();
    canvas.drawPath(
      nearHill,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0x44152F22), Color(0xAA0A1D13)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _SplashBackdropPainter oldDelegate) => false;
}

class _HomeLoadingView extends StatefulWidget {
  const _HomeLoadingView();

  @override
  State<_HomeLoadingView> createState() => _HomeLoadingViewState();
}

class _HomeLoadingViewState extends State<_HomeLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final wide = screenWidth >= 900;
    final horizontalPadding = screenWidth >= 700 ? 28.0 : 20.0;
    final contentWidth = math.min(screenWidth, 680.0);

    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        bottom: wide,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Semantics(
              label: 'Memuat beranda',
              liveRegion: true,
              child: ExcludeSemantics(
                child: AnimatedBuilder(
                  animation: _shimmer,
                  builder: (context, _) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(0, 14, 0, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        BrandWordmark(
                                          text: 'Halo,',
                                          fontSize: 23,
                                          letterSpacing: 0,
                                        ),
                                        const SizedBox(width: 7),
                                        _HomeSkeletonBlock(
                                          shimmer: _shimmer.value,
                                          width: 104,
                                          height: 13,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      'Jelajahi pesona Luak Limopuluah',
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              _loadingHeaderIcon(scheme, Icons.search_rounded),
                              const SizedBox(width: 8),
                              _loadingHeaderIcon(
                                scheme,
                                Icons.notifications_none_rounded,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 34,
                          child: ListView(
                            padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding,
                            ),
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final width in [76.0, 65.0, 112.0, 82.0])
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _HomeSkeletonBlock(
                                    shimmer: _shimmer.value,
                                    width: width,
                                    height: 30,
                                    radius: 16,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            'Cerita di sekitar',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 192,
                          child: ListView.separated(
                            padding: EdgeInsets.symmetric(
                              horizontal: horizontalPadding,
                            ),
                            scrollDirection: Axis.horizontal,
                            itemCount: 6,
                            separatorBuilder: (context, index) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) => ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: SizedBox(
                                width: 128,
                                height: 192,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _HomeSkeletonBlock(
                                      shimmer: _shimmer.value,
                                      width: 128,
                                      height: 192,
                                      radius: 18,
                                    ),
                                    if (index == 0)
                                      Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 38,
                                            height: 38,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: scheme.primary
                                                    .withValues(alpha: 0.62),
                                                width: 2,
                                              ),
                                            ),
                                            child: Icon(
                                              Icons.add_rounded,
                                              color: scheme.primary,
                                              size: 27,
                                            ),
                                          ),
                                          const SizedBox(height: 9),
                                          Text(
                                            'Tambah cerita',
                                            style: TextStyle(
                                              color: scheme.onSurfaceVariant,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Positioned(
                                        left: 8,
                                        right: 7,
                                        bottom: 10,
                                        child: Row(
                                          children: [
                                            _HomeSkeletonBlock(
                                              shimmer: _shimmer.value,
                                              width: 34,
                                              height: 34,
                                              radius: 17,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  _HomeSkeletonBlock(
                                                    shimmer: _shimmer.value,
                                                    width: 58,
                                                    height: 7,
                                                    radius: 4,
                                                  ),
                                                  const SizedBox(height: 5),
                                                  _HomeSkeletonBlock(
                                                    shimmer: _shimmer.value,
                                                    width: 42,
                                                    height: 6,
                                                    radius: 3,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: _HomeSkeletonCard(
                              shimmer: _shimmer.value,
                              width: contentWidth,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Align(
                          alignment: Alignment.topCenter,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 680),
                            child: _HomeSkeletonCard(
                              shimmer: _shimmer.value,
                              width: contentWidth,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : IgnorePointer(
              child: _AnimatedBottomNavigationBar(
                selectedIndex: 0,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Feed',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.explore_outlined),
                    selectedIcon: Icon(Icons.explore_rounded),
                    label: 'Jelajah',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.location_on_outlined),
                    selectedIcon: Icon(Icons.location_on_rounded),
                    label: 'Peta Spot',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Profil',
                  ),
                ],
                onDestinationSelected: (_) {},
              ),
            ),
    );
  }

  Widget _loadingHeaderIcon(ColorScheme scheme, IconData icon) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, size: 20, color: scheme.onSurface),
  );
}

class _HomeSkeletonCard extends StatelessWidget {
  const _HomeSkeletonCard({required this.shimmer, required this.width});

  final double shimmer;
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 700;
    final contentWidth = math.max(0.0, width - 32);
    return Container(
      width: double.infinity,
      margin: EdgeInsets.symmetric(horizontal: compact ? 0 : 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(compact ? 0 : 20),
        border: compact ? null : Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
            child: Row(
              children: [
                _HomeSkeletonBlock(
                  shimmer: shimmer,
                  width: 40,
                  height: 40,
                  radius: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HomeSkeletonBlock(
                        shimmer: shimmer,
                        width: math.min(contentWidth * 0.42, 170),
                        height: 8,
                        radius: 4,
                      ),
                      const SizedBox(height: 7),
                      _HomeSkeletonBlock(
                        shimmer: shimmer,
                        width: math.min(contentWidth * 0.56, 205),
                        height: 6,
                        radius: 3,
                      ),
                    ],
                  ),
                ),
                _HomeSkeletonBlock(
                  shimmer: shimmer,
                  width: 24,
                  height: 10,
                  radius: 5,
                ),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: compact ? 1 : 1.18,
            child: _HomeSkeletonBlock(
              shimmer: shimmer,
              width: double.infinity,
              height: double.infinity,
              radius: 0,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    for (var index = 0; index < 3; index++) ...[
                      _HomeSkeletonBlock(
                        shimmer: shimmer,
                        width: 24,
                        height: 24,
                        radius: 12,
                      ),
                      const SizedBox(width: 14),
                    ],
                    const Spacer(),
                    _HomeSkeletonBlock(
                      shimmer: shimmer,
                      width: 24,
                      height: 24,
                      radius: 12,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _HomeSkeletonBlock(
                  shimmer: shimmer,
                  width: contentWidth * 0.88,
                  height: 9,
                  radius: 4,
                ),
                const SizedBox(height: 8),
                _HomeSkeletonBlock(
                  shimmer: shimmer,
                  width: contentWidth,
                  height: 8,
                  radius: 4,
                ),
                const SizedBox(height: 7),
                _HomeSkeletonBlock(
                  shimmer: shimmer,
                  width: contentWidth * 0.68,
                  height: 8,
                  radius: 4,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSkeletonBlock extends StatelessWidget {
  const _HomeSkeletonBlock({
    required this.shimmer,
    required this.width,
    required this.height,
    this.radius = 8,
  });

  final double shimmer;
  final double width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shift = shimmer * 4;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.2)),
        gradient: LinearGradient(
          begin: Alignment(-1.5 + shift, 0),
          end: Alignment(-0.5 + shift, 0),
          colors: [
            scheme.surfaceContainerLow,
            scheme.surfaceContainerHigh,
            scheme.surfaceContainerLow,
          ],
        ),
      ),
    );
  }
}

class LuakExplorerApp extends StatefulWidget {
  const LuakExplorerApp({
    required this.configured,
    required this.preferences,
    required this.initialThemeMode,
    required this.initializeBackend,
    super.key,
  });

  final bool configured;
  final SharedPreferences preferences;
  final ThemeMode initialThemeMode;
  final Future<void> Function() initializeBackend;

  @override
  State<LuakExplorerApp> createState() => _LuakExplorerAppState();
}

class _LuakExplorerAppState extends State<LuakExplorerApp> {
  late ThemeMode _themeMode = widget.initialThemeMode;

  void _setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    setState(() => _themeMode = mode);
    widget.preferences.setString(
      'app_theme_mode',
      mode == ThemeMode.dark ? 'dark' : 'light',
    );
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Luak Explorer',
    debugShowCheckedModeBanner: false,
    themeAnimationDuration: const Duration(milliseconds: 450),
    themeAnimationCurve: Curves.easeInOutCubic,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: _paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _forest,
        primary: _forest,
        secondary: _clay,
        surface: Colors.white,
        onSurface: _ink,
        onSurfaceVariant: _muted,
        outlineVariant: const Color(0xFFE2E4DC),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        shape: Border(bottom: BorderSide(color: Color(0xFFE2E4DC))),
        titleTextStyle: TextStyle(
          fontFamily: 'serif',
          color: _ink,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.25,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: const Color(0x1C173D2A),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFFE2E4DC)),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE2E4DC),
        thickness: 1,
        space: 1,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shadowColor: const Color(0x26172A1F),
        elevation: 18,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: Color(0xFFE2E4DC)),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: 'serif',
          color: _ink,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        contentTextStyle: const TextStyle(
          color: _ink,
          fontSize: 14,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 16,
        modalElevation: 20,
        showDragHandle: true,
        dragHandleColor: Color(0xFFC9D2C7),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          side: BorderSide(color: Color(0xFFE8E2D5)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE8E2D5)),
        ),
        textStyle: const TextStyle(
          color: _ink,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFFE7EFE8),
        side: const BorderSide(color: Color(0xFFE0E7DF)),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: const TextStyle(
          color: _ink,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: _forest,
        textColor: _ink,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAF7),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFE1E8DF), width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFE1E8DF), width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: _clay, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD64545)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD64545), width: 1.5),
        ),
        labelStyle: const TextStyle(color: _muted, fontSize: 13),
        hintStyle: const TextStyle(color: Color(0xFF9AA69C), fontSize: 13),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(Colors.white),
          elevation: const WidgetStatePropertyAll(10),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 6),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8FAF7),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: Color(0xFFE1E8DF)),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 17),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          side: const BorderSide(color: Color(0xFFB9C8BA), width: 1.2),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        backgroundColor: const Color(0xFF18311F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontFamily: 'serif',
          color: _ink,
          fontSize: 24,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.35,
        ),
        titleLarge: TextStyle(
          fontFamily: 'serif',
          color: _ink,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
        titleMedium: TextStyle(
          fontFamily: 'serif',
          color: _ink,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(color: _ink, fontSize: 14, height: 1.45),
        bodySmall: TextStyle(color: _muted, fontSize: 12, height: 1.4),
      ),
    ),
    darkTheme: ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: _night,
      colorScheme: ColorScheme.fromSeed(
        brightness: Brightness.dark,
        seedColor: _nightSage,
        primary: _nightSage,
        onPrimary: _night,
        primaryContainer: const Color(0xFF294333),
        onPrimaryContainer: const Color(0xFFD8F0D1),
        secondary: _nightEucalyptus,
        onSecondary: const Color(0xFF17362A),
        secondaryContainer: const Color(0xFF29463A),
        onSecondaryContainer: const Color(0xFFD6EBDD),
        tertiary: _nightMint,
        onTertiary: const Color(0xFF003731),
        tertiaryContainer: const Color(0xFF005047),
        onTertiaryContainer: const Color(0xFFA2F2E0),
        surface: _nightSurface,
        onSurface: const Color(0xFFEEF3EC),
        onSurfaceVariant: const Color(0xFFA3B0A5),
        outline: const Color(0xFFA3B0A5),
        outlineVariant: _nightOutline,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _night,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: Border(bottom: BorderSide(color: _nightOutline)),
        titleTextStyle: TextStyle(
          fontFamily: 'serif',
          color: Color(0xFFEEF3EC),
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: _nightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.36),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: _nightOutline),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: _nightOutline,
        thickness: 1,
        space: 1,
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontFamily: 'serif',
          color: Color(0xFFE8F0E8),
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
        titleLarge: TextStyle(
          fontFamily: 'serif',
          color: Color(0xFFE8F0E8),
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
        titleMedium: TextStyle(
          fontFamily: 'serif',
          color: Color(0xFFE8F0E8),
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        bodyMedium: TextStyle(
          color: Color(0xFFE2EAE2),
          fontSize: 14,
          height: 1.45,
        ),
        bodySmall: TextStyle(
          color: Color(0xFFAAB8AB),
          fontSize: 12,
          height: 1.4,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: _nightRaised,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: _nightOutline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: _nightOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: _nightSage, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFFFB4AB)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFFFB4AB), width: 1.5),
        ),
        labelStyle: const TextStyle(color: Color(0xFFB1BEB2), fontSize: 13),
        hintStyle: const TextStyle(color: Color(0xFF8C9A8F), fontSize: 13),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        menuStyle: MenuStyle(
          backgroundColor: const WidgetStatePropertyAll(_nightRaised),
          elevation: const WidgetStatePropertyAll(10),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 6),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _nightRaised,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(15),
            borderSide: const BorderSide(color: _nightOutline),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: _nightSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: 0.48),
        elevation: 18,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: const BorderSide(color: _nightOutline),
        ),
        titleTextStyle: const TextStyle(
          fontFamily: 'serif',
          color: Color(0xFFE6EEE7),
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: const TextStyle(
          color: Color(0xFFE2EAE2),
          fontSize: 14,
          height: 1.45,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: _nightSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 16,
        modalElevation: 20,
        showDragHandle: true,
        dragHandleColor: Color(0xFF718477),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          side: BorderSide(color: _nightOutline),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: _nightRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _nightOutline),
        ),
        textStyle: const TextStyle(
          color: Color(0xFFE2EAE2),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: _nightRaised,
        selectedColor: const Color(0xFF294333),
        side: const BorderSide(color: _nightOutline),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        labelStyle: const TextStyle(
          color: Color(0xFFE2EAE2),
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: _nightSage,
        textColor: const Color(0xFFE2EAE2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _nightSage,
          foregroundColor: _night,
          disabledBackgroundColor: const Color(0xFF2A382E),
          disabledForegroundColor: const Color(0xFF829186),
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 17),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          side: const BorderSide(color: Color(0xFF718477), width: 1.2),
          foregroundColor: _nightSage,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: _nightSage,
        foregroundColor: _night,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: _nightSage,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        backgroundColor: const Color(0xFF2A382E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentTextStyle: const TextStyle(
          color: Color(0xFFE6EEE7),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
        insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      ),
    ),
    themeMode: _themeMode,
    home: SplashScreen(
      configured: widget.configured,
      onThemeModeChanged: _setThemeMode,
      initializeBackend: widget.initializeBackend,
    ),
  );
}

class ExplorerShell extends StatefulWidget {
  const ExplorerShell({
    required this.onThemeModeChanged,
    this.isGuest = false,
    super.key,
  });

  final ValueChanged<ThemeMode> onThemeModeChanged;
  final bool isGuest;

  @override
  State<ExplorerShell> createState() => _ExplorerShellState();
}

class _ExplorerShellState extends State<ExplorerShell>
    with SingleTickerProviderStateMixin {
  final _repository = ExplorerRepository(Supabase.instance.client);
  Timer? _railHoverTimer;
  late final AnimationController _tabTransitionController;
  int _tab = 0;
  bool _railExtended = false;
  AppRole _role = AppRole.penjelajah;
  JsonMap? _profile;
  List<Spot> _spots = [];
  List<Story> _stories = [];
  List<TravelCollection> _collections = [];
  List<TravelCollection> _publicCollections = [];
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _districts = [];
  Set<String> _saved = {};
  bool _loading = true;
  bool _hasLoaded = false;
  Object? _loadError;

  void _setRailExtended(bool extended) {
    _railHoverTimer?.cancel();
    _railHoverTimer = Timer(Duration(milliseconds: extended ? 70 : 220), () {
      if (mounted && _railExtended != extended) {
        setState(() => _railExtended = extended);
      }
    });
  }

  void _selectTab(int index) {
    if (index == _tab || index < 0) return;
    setState(() => _tab = index);
    _tabTransitionController.forward(from: 0);
  }

  @override
  void dispose() {
    _railHoverTimer?.cancel();
    _tabTransitionController.dispose();
    super.dispose();
  }

  void _requestRegistration({bool startInSignUp = true}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => SignInPage(
          startInSignUp: startInSignUp,
          closeAfterAuthentication: true,
        ),
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi keluar'),
        content: const Text('Apakah Anda yakin mau keluar?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            child: const Text('Ya, keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await Supabase.instance.client.auth.signOut();
    }
  }

  @override
  void initState() {
    super.initState();
    _tabTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1,
    );
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      // Saat refresh, pertahankan halaman yang sedang terlihat. Loading penuh
      // hanya dipakai pada pemuatan pertama ketika belum ada data.
      _loading = !_hasLoaded;
      _loadError = null;
    });
    try {
      final user = Supabase.instance.client.auth.currentUser;
      if (user == null && !widget.isGuest) {
        throw const AuthException(
          'Sesi login sudah berakhir. Silakan masuk kembali.',
        );
      }
      final userId = user?.id;
      final profile = userId == null ? null : await _repository.getMyProfile();
      final role = profile == null
          ? AppRole.penjelajah
          : appRoleFromJson(asJsonMap(profile['roles']));
      final results = await Future.wait<dynamic>([
        _repository.getApprovedSpots(),
        if (userId != null)
          _repository.getBookmarkedSpotIds(userId)
        else
          Future<Set<String>>.value(<String>{}),
        _repository.getActiveStories(),
        if (userId != null)
          _repository.getMyCollections()
        else
          Future<List<TravelCollection>>.value(<TravelCollection>[]),
        if (userId != null)
          _repository.getPublicCollections()
        else
          Future<List<TravelCollection>>.value(<TravelCollection>[]),
        _repository.getCategories(),
        _repository.getDistricts(),
      ]);
      final spots = results[0] as List<Spot>;
      final saved = results[1] as Set<String>;
      final stories = results[2] as List<Story>;
      final collections = results[3] as List<TravelCollection>;
      final publicCollections = results[4] as List<TravelCollection>;
      final categories = results[5] as List<Map<String, dynamic>>;
      final districts = results[6] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _role = role;
        _profile = profile;
        _spots = spots;
        _saved = saved;
        _stories = stories;
        _collections = collections;
        _publicCollections = publicCollections;
        _categories = categories;
        _districts = districts;
        _loading = false;
        _hasLoaded = true;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  Future<bool> _toggleSaved(Spot spot) async {
    if (widget.isGuest) {
      _requestRegistration();
      return false;
    }
    try {
      final saved = await _repository.toggleBookmark(spot.id);
      if (!mounted) return false;
      setState(() {
        if (saved) {
          _saved.add(spot.id);
        } else {
          _saved.remove(spot.id);
        }
      });
      return true;
    } on Exception catch (error) {
      if (mounted) _showMessage(context, 'Bookmark gagal disimpan: $error');
      return false;
    }
  }

  Future<void> _toggleLike(Spot spot) async {
    if (widget.isGuest) {
      _requestRegistration();
      return;
    }
    try {
      await _repository.toggleSpotLike(spot.id);
      await _loadData();
    } on Exception catch (error) {
      if (mounted) _showMessage(context, 'Like gagal disimpan: $error');
    }
  }

  Future<void> _refreshCollections() async {
    final collections = await _repository.getMyCollections();
    final publicCollections = await _repository.getPublicCollections();
    if (mounted) {
      setState(() {
        _collections = collections;
        _publicCollections = publicCollections;
      });
    }
  }

  void _openSpot(Spot spot) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SpotDetailPage(
          spot: spot,
          isSaved: _saved.contains(spot.id),
          role: _role,
          isGuest: widget.isGuest,
          onRequestRegistration: _requestRegistration,
          onSave: () => _toggleSaved(spot),
          repository: _repository,
          onCollectionChanged: _refreshCollections,
          onDataChanged: _loadData,
        ),
      ),
    );
  }

  Future<void> _createStoryFromFeed() async {
    if (widget.isGuest) {
      _requestRegistration();
      return;
    }
    if (_spots.isEmpty) {
      _showMessage(context, 'Belum ada spot yang bisa dipilih untuk cerita.');
      return;
    }
    final title = TextEditingController(text: 'Cerita baru');
    Spot selectedSpot = _spots.first;
    Uint8List? imageBytes;
    String? imageName;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final scheme = Theme.of(context).colorScheme;

          Future<void> pickPhoto() async {
            try {
              final files = await FilePicker.pickFiles(type: FileType.image);
              if (!context.mounted || files.isEmpty) return;
              final file = files.first;
              final bytes = await file.readAsBytes();
              if (!context.mounted) return;
              setDialogState(() {
                imageBytes = bytes;
                imageName = file.name;
              });
            } on Exception catch (error) {
              if (context.mounted) {
                _showMessage(context, 'Foto gagal dipilih: $error');
              }
            }
          }

          return AlertDialog(
            scrollable: true,
            constraints: const BoxConstraints(maxWidth: 520),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            titlePadding: const EdgeInsets.fromLTRB(22, 18, 18, 10),
            contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
            actionsPadding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
            title: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [
                        scheme.primary,
                        scheme.secondary,
                        scheme.tertiary,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.18),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.auto_stories_rounded,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tambah cerita',
                        style: TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Bagikan momen terbaikmu',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.pop(dialogContext, false),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: pickPhoto,
                        child: SizedBox(
                          width: 190,
                          height: 252,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (imageBytes != null)
                                Image.memory(imageBytes!, fit: BoxFit.cover)
                              else
                                const DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0xFF143D2B),
                                        Color(0xFF286248),
                                        Color(0xFF9B8258),
                                      ],
                                    ),
                                  ),
                                  child: Center(
                                    child: Icon(
                                      Icons.landscape_rounded,
                                      color: Colors.white24,
                                      size: 112,
                                    ),
                                  ),
                                ),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0x55000000),
                                      Colors.transparent,
                                      Color(0xD9000000),
                                    ],
                                    stops: [0, 0.48, 1],
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 12,
                                left: 12,
                                right: 12,
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.3,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: Colors.white24,
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.schedule_rounded,
                                            color: Colors.white,
                                            size: 13,
                                          ),
                                          SizedBox(width: 5),
                                          Text(
                                            '24 JAM',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.7,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Spacer(),
                                    if (imageBytes != null)
                                      IconButton(
                                        tooltip: 'Ganti foto',
                                        onPressed: pickPhoto,
                                        style: IconButton.styleFrom(
                                          backgroundColor: Colors.black
                                              .withValues(alpha: 0.3),
                                          foregroundColor: Colors.white,
                                        ),
                                        icon: const Icon(
                                          Icons.edit_rounded,
                                          size: 17,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              Positioned(
                                left: 15,
                                right: 15,
                                bottom: 16,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (imageBytes == null) ...[
                                      const Icon(
                                        Icons.add_a_photo_outlined,
                                        color: Colors.white,
                                        size: 26,
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Pilih foto untuk ceritamu',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      const Text(
                                        'Ketuk untuk membuka galeri',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ] else ...[
                                      Text(
                                        selectedSpot.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        title.text.trim().isEmpty
                                            ? 'Cerita baru'
                                            : title.text.trim(),
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 17,
                                          height: 1.15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<Spot>(
                    initialValue: selectedSpot,
                    decoration: InputDecoration(
                      labelText: 'Lokasi cerita',
                      prefixIcon: const Icon(Icons.location_on_outlined),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 16,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    items: _spots
                        .map(
                          (spot) => DropdownMenuItem(
                            value: spot,
                            child: Text(
                              spot.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (spot) {
                      if (spot != null) {
                        setDialogState(() => selectedSpot = spot);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: title,
                    maxLength: 80,
                    onChanged: (_) => setDialogState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Keterangan cerita',
                      prefixIcon: const Icon(Icons.edit_note_outlined),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      counterText: '',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          size: 17,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Cerita akan tampil selama 24 jam.',
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                ),
                onPressed: imageBytes == null
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.send_rounded, size: 17),
                    SizedBox(width: 8),
                    Text('Bagikan cerita'),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
    if (result == true && imageBytes != null && imageName != null) {
      try {
        final url = await _repository.uploadStoryMedia(
          spotId: selectedSpot.id,
          bytes: imageBytes!,
          fileName: imageName!,
          contentType: 'image/jpeg',
        );
        await _repository.createStory(
          spotId: selectedSpot.id,
          title: title.text.trim().isEmpty ? 'Cerita baru' : title.text.trim(),
          mediaUrl: url,
          expiresAt: DateTime.now().add(const Duration(hours: 24)),
        );
        await _loadData();
        if (mounted) _showMessage(context, 'Cerita berhasil ditambahkan.');
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Cerita gagal ditambahkan: $error');
      }
    } else if (result == true && mounted) {
      _showMessage(context, 'Foto cerita wajib dipilih.');
    }
    title.dispose();
  }

  void _openCollection(TravelCollection collection) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => CollectionDetailPage(
          collection: collection,
          entries: _repository.getCollectionEntries(collection.id),
          onOpenSpot: _openSpot,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const _HomeLoadingView();
    }
    if (_loadError != null && !_hasLoaded) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 42,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Data Supabase gagal dimuat',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
                const SizedBox(height: 8),
                SelectableText('$_loadError', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _loadData,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final pages = [
      FeedPage(
        spots: _spots,
        stories: _stories,
        saved: _saved,
        isGuest: widget.isGuest,
        onRequestRegistration: (startInSignUp) =>
            _requestRegistration(startInSignUp: startInSignUp),
        greetingName: jsonString(_profile?['nama']).isNotEmpty
            ? jsonString(_profile?['nama'])
            : 'Penjelajah',
        canAddStory: !widget.isGuest,
        onSave: _toggleSaved,
        onLike: _toggleLike,
        onShare: (spot) {
          if (widget.isGuest) {
            _requestRegistration();
            return;
          }
          _shareSpot(context, spot, repository: _repository);
        },
        onOpen: _openSpot,
        onOpenStory: (story) async {
          await _openStoryViewer(context, story, _stories, _repository);
        },
        onAddStory: _createStoryFromFeed,
        onOpenTips: (spot) {
          if (widget.isGuest) {
            _requestRegistration();
            return;
          }
          _showTipsSheet(context, _repository, spot, onSubmitted: _loadData);
        },
        onExplore: () => _selectTab(1),
        onNotifications: () {
          if (widget.isGuest) {
            _requestRegistration();
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => NotificationsPage(repository: _repository),
            ),
          );
        },
      ),
      ExplorePage(
        spots: _spots,
        categories: _categories,
        districts: _districts,
        saved: _saved,
        canSuggestSpot: !widget.isGuest,
        onSave: _toggleSaved,
        onOpen: _openSpot,
        onSubmitSpot:
            ({
              required name,
              required slug,
              required summary,
              required districtId,
              required categoryId,
              latitude,
              longitude,
              required mediaFiles,
            }) async {
              if (widget.isGuest) {
                _requestRegistration();
                return;
              }
              final spotId = await _repository.createSpot(
                name: name,
                slug: slug,
                summary: summary,
                districtId: districtId,
                categoryId: categoryId,
                latitude: latitude,
                longitude: longitude,
              );
              final photoCoverIndex = mediaFiles.indexWhere(
                (file) => !file.isVideo,
              );
              final coverIndex = photoCoverIndex < 0 ? 0 : photoCoverIndex;
              for (var index = 0; index < mediaFiles.length; index++) {
                final file = mediaFiles[index];
                final bytes = await file.readAsBytes();
                await _repository.uploadSpotMedia(
                  spotId: spotId,
                  bytes: bytes,
                  fileName: file.name,
                  contentType: file.contentType,
                  mediaTypeId: file.isVideo ? 2 : 1,
                  isCover: index == coverIndex,
                  position: index,
                );
              }
              await _loadData();
              if (context.mounted) {
                _showMessage(
                  context,
                  'Usulan spot terkirim dan menunggu verifikasi.',
                );
              }
            },
      ),
      NearbyPage(spots: _spots, onOpen: _openSpot),
      if (widget.isGuest)
        _GuestProfilePage(
          onSignUp: _requestRegistration,
          onSignIn: () => _requestRegistration(startInSignUp: false),
        )
      else
        SavedPage(
          savedSpots: _spots.where((spot) => _saved.contains(spot.id)).toList(),
          collections: _collections,
          publicCollections: _publicCollections,
          role: _role,
          onThemeModeChanged: widget.onThemeModeChanged,
          repository: _repository,
          profileName: jsonString(_profile?['nama']).isNotEmpty
              ? jsonString(_profile?['nama'])
              : Supabase.instance.client.auth.currentUser?.email ??
                    'Penjelajah',
          username: jsonString(_profile?['username']).isNotEmpty
              ? jsonString(_profile?['username'])
              : 'penjelajah',
          onOpen: _openSpot,
          onOpenCollection: _openCollection,
          onSignOut: _confirmSignOut,
          onRefresh: _loadData,
          onCreateCollection:
              ({
                required title,
                required description,
                required isPublic,
              }) async {
                await _repository.createCollection(
                  title: title,
                  description: description,
                  isPublic: isPublic,
                );
                await _loadData();
              },
        ),
      if (_role == AppRole.admin)
        AdminPage(
          repository: _repository,
          onOpenSpot: _openSpot,
          onDataChanged: _loadData,
          onExitAdmin: () => _selectTab(0),
        ),
    ];

    final destinations = [
      const NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home_rounded),
        label: 'Feed',
      ),
      const NavigationDestination(
        icon: Icon(Icons.explore_outlined),
        selectedIcon: Icon(Icons.explore_rounded),
        label: 'Jelajah',
      ),
      const NavigationDestination(
        icon: Icon(Icons.location_on_outlined),
        selectedIcon: Icon(Icons.location_on_rounded),
        label: 'Peta Spot',
      ),
      const NavigationDestination(
        icon: Icon(Icons.person_outline_rounded),
        selectedIcon: Icon(Icons.person_rounded),
        label: 'Profil',
      ),
      if (_role == AppRole.admin)
        const NavigationDestination(
          icon: Icon(Icons.admin_panel_settings_outlined),
          selectedIcon: Icon(Icons.admin_panel_settings),
          label: 'Admin',
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final scheme = Theme.of(context).colorScheme;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final wide = constraints.maxWidth >= 900;
        final content = AnimatedBuilder(
          animation: _tabTransitionController,
          builder: (context, child) {
            final animation = CurvedAnimation(
              parent: _tabTransitionController,
              curve: Curves.easeOutCubic,
            );
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.018),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: IndexedStack(index: _tab, children: pages),
            ),
          ),
        );
        final adminTabHasOwnRefresh = _role == AppRole.admin && _tab == 4;
        final mobileContent = adminTabHasOwnRefresh
            ? content
            : RefreshIndicator(
                onRefresh: _loadData,
                color: scheme.primary,
                backgroundColor: scheme.surface,
                displacement: 42,
                edgeOffset: 8,
                child: content,
              );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: isDark ? _night : _paper,
            statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          ),
          child: Scaffold(
          body: SafeArea(
            bottom: !wide,
            child: wide && !(_role == AppRole.admin && _tab == 4)
                ? Row(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
                        child: MouseRegion(
                          cursor: SystemMouseCursors.click,
                          onEnter: (_) => _setRailExtended(true),
                          onExit: (_) => _setRailExtended(false),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 420),
                            curve: Curves.easeInOutCubic,
                            width: _railExtended ? 248 : 80,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  scheme.surface,
                                  scheme.surfaceContainerLow,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: scheme.outlineVariant.withValues(
                                  alpha: isDark ? 0.72 : 0.84,
                                ),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: scheme.shadow.withValues(
                                    alpha: isDark ? 0.28 : 0.11,
                                  ),
                                  blurRadius: _railExtended ? 36 : 24,
                                  spreadRadius: _railExtended ? 1 : 0,
                                  offset: Offset(_railExtended ? 8 : 4, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Stack(
                                children: [
                                  Positioned(
                                    top: 0,
                                    left: 28,
                                    right: 28,
                                    child: Container(
                                      height: 3,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            scheme.primary.withValues(alpha: 0),
                                            scheme.primary.withValues(
                                              alpha: 0.7,
                                            ),
                                            scheme.tertiary.withValues(
                                              alpha: 0.55,
                                            ),
                                            scheme.primary.withValues(alpha: 0),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                  Column(
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          20,
                                          14,
                                          16,
                                        ),
                                        child: SizedBox(
                                          height: 48,
                                          child: AnimatedSwitcher(
                                            duration: const Duration(
                                              milliseconds: 300,
                                            ),
                                            switchInCurve: Curves.easeOutCubic,
                                            switchOutCurve: Curves.easeInCubic,
                                            transitionBuilder:
                                                (child, animation) =>
                                                    FadeTransition(
                                                      opacity: animation,
                                                      child: SlideTransition(
                                                        position: Tween<Offset>(
                                                          begin: const Offset(
                                                            0,
                                                            0.08,
                                                          ),
                                                          end: Offset.zero,
                                                        ).animate(animation),
                                                        child: child,
                                                      ),
                                                    ),
                                            child: _railExtended
                                                ? Row(
                                                    key: const ValueKey(
                                                      'expanded-brand',
                                                    ),
                                                    children: [
                                                      const _BrandMark(),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Column(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            BrandWordmark(
                                                              text: 'Luak Explorer',
                                                              fontSize: 16,
                                                              letterSpacing:
                                                                  -0.1,
                                                            ),
                                                            const SizedBox(
                                                              height: 3,
                                                            ),
                                                            Text(
                                                              'PAYAKUMBUH · 50 KOTA',
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                color: scheme
                                                                    .onSurfaceVariant,
                                                                fontSize: 8,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                letterSpacing:
                                                                    0.8,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  )
                                                : const Center(
                                                    key: ValueKey(
                                                      'collapsed-brand',
                                                    ),
                                                    child: _BrandMark(),
                                                  ),
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        child: Divider(
                                          height: 1,
                                          color: scheme.outlineVariant
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Expanded(
                                        child: _DesktopSidebarAccordion(
                                          destinations: destinations,
                                          selectedIndex: _tab,
                                          expanded: _railExtended,
                                          onSelect: _selectTab,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          12,
                                          8,
                                          12,
                                          14,
                                        ),
                                        child: Tooltip(
                                          message:
                                              'Payakumbuh & Lima Puluh Kota',
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 300,
                                            ),
                                            curve: Curves.easeOutCubic,
                                            height: 42,
                                            padding: EdgeInsets.symmetric(
                                              horizontal: _railExtended
                                                  ? 12
                                                  : 0,
                                            ),
                                            decoration: BoxDecoration(
                                              color: scheme.primaryContainer
                                                  .withValues(
                                                    alpha: isDark ? 0.48 : 0.58,
                                                  ),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: scheme.primary
                                                    .withValues(alpha: 0.1),
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisAlignment: _railExtended
                                                  ? MainAxisAlignment.start
                                                  : MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  Icons.landscape_outlined,
                                                  size: 17,
                                                  color: scheme.primary,
                                                ),
                                                if (_railExtended) ...[
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      'JELAJAHI SUMATERA BARAT',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: scheme
                                                            .onSurfaceVariant,
                                                        fontSize: 8,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        letterSpacing: 0.55,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const VerticalDivider(width: 1, thickness: 1),
                      Expanded(child: content),
                    ],
                  )
                : mobileContent,
          ),
          bottomNavigationBar: wide
              ? null
              : _AnimatedBottomNavigationBar(
                  selectedIndex: _tab,
                  destinations: destinations,
                  onDestinationSelected: _selectTab,
                ),
          ),
        );
      },
    );
  }
}

class _DesktopSidebarAccordion extends StatefulWidget {
  const _DesktopSidebarAccordion({
    required this.destinations,
    required this.selectedIndex,
    required this.expanded,
    required this.onSelect,
  });

  final List<NavigationDestination> destinations;
  final int selectedIndex;
  final bool expanded;
  final ValueChanged<int> onSelect;

  @override
  State<_DesktopSidebarAccordion> createState() =>
      _DesktopSidebarAccordionState();
}

class _DesktopSidebarAccordionState extends State<_DesktopSidebarAccordion> {
  late int _openGroup = widget.selectedIndex < 3 ? 0 : 1;

  @override
  void didUpdateWidget(covariant _DesktopSidebarAccordion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex) {
      _openGroup = widget.selectedIndex < 3 ? 0 : 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final groups = [
      (title: 'Jelajahi', icon: Icons.menu_rounded, indices: [0, 1, 2]),
      (
        title: 'Akun',
        icon: Icons.manage_accounts_outlined,
        indices: List.generate(widget.destinations.length - 3, (i) => i + 3),
      ),
    ];

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      children: [
        for (var groupIndex = 0; groupIndex < groups.length; groupIndex++)
          Builder(
            builder: (context) {
              final group = groups[groupIndex];
              final isOpen = _openGroup == groupIndex;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  children: [
                    Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() {
                          _openGroup = isOpen ? -1 : groupIndex;
                        }),
                        child: SizedBox(
                          height: 48,
                          child: Row(
                            children: [
                              SizedBox(
                                width: 62,
                                child: Icon(
                                  group.icon,
                                  size: 24,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              ClipRect(
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeInOutCubic,
                                  width: widget.expanded ? 122 : 0,
                                  child: AnimatedOpacity(
                                    duration: const Duration(milliseconds: 180),
                                    opacity: widget.expanded ? 1 : 0,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            group.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: scheme.onSurfaceVariant,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        AnimatedRotation(
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          turns: isOpen ? 0.5 : 0,
                                          child: Icon(
                                            Icons.keyboard_arrow_down_rounded,
                                            size: 19,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    ClipRect(
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeInOutCubic,
                        alignment: Alignment.topCenter,
                        child: isOpen
                            ? Column(
                                children: [
                                  for (final index in group.indices)
                                    _SidebarAccordionItem(
                                      destination: widget.destinations[index],
                                      selected: widget.selectedIndex == index,
                                      expanded: widget.expanded,
                                      onTap: () => widget.onSelect(index),
                                    ),
                                ],
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}

class _SidebarAccordionItem extends StatelessWidget {
  const _SidebarAccordionItem({
    required this.destination,
    required this.selected,
    required this.expanded,
    required this.onTap,
  });

  final NavigationDestination destination;
  final bool selected;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 12),
      child: Material(
        color: selected ? scheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  child: IconTheme(
                    data: IconThemeData(
                      size: 24,
                      color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                    ),
                    child: selected
                        ? destination.selectedIcon ?? destination.icon
                        : destination.icon,
                  ),
                ),
                ClipRect(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeInOutCubic,
                    width: expanded ? 132 : 0,
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 180),
                      opacity: expanded ? 1 : 0,
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedBottomNavigationBar extends StatelessWidget {
  const _AnimatedBottomNavigationBar({
    required this.selectedIndex,
    required this.destinations,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final List<NavigationDestination> destinations;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                scheme.surface.withValues(alpha: isDark ? 0.96 : 0.93),
                Color.alphaBlend(
                  scheme.primary.withValues(alpha: isDark ? 0.12 : 0.055),
                  scheme.surface,
                ),
              ],
            ),
            border: Border(
              top: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.68),
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: isDark ? 0.22 : 0.08),
                blurRadius: 24,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
              child: Row(
                children: [
                  for (var index = 0; index < destinations.length; index++)
                    Expanded(
                      child: _BottomNavigationItem(
                        destination: destinations[index],
                        selected: selectedIndex == index,
                        onTap: () => onDestinationSelected(index),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavigationItem extends StatelessWidget {
  const _BottomNavigationItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavigationDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        child: SizedBox(
          height: 56,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.easeInOutCubic,
                      width: selected ? 56 : 40,
                      height: 32,
                      decoration: BoxDecoration(
                        color: selected ? null : Colors.transparent,
                        gradient: selected
                            ? LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  scheme.primary,
                                  Color.alphaBlend(
                                    scheme.secondary.withValues(alpha: 0.16),
                                    scheme.primary,
                                  ),
                                ],
                              )
                            : null,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: selected
                              ? scheme.primary.withValues(alpha: 0.12)
                              : Colors.transparent,
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: scheme.primary.withValues(alpha: 0.1),
                                  blurRadius: 12,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: ScaleTransition(
                                  scale: Tween<double>(
                                    begin: 0.82,
                                    end: 1,
                                  ).animate(
                                    CurvedAnimation(
                                      parent: animation,
                                      curve: Curves.easeOutBack,
                                    ),
                                  ),
                                  child: child,
                                ),
                              ),
                          child: IconTheme(
                            key: ValueKey(selected),
                            data: IconThemeData(
                              size: 24,
                              color: selected
                                  ? scheme.onPrimary
                                  : scheme.onSurfaceVariant,
                            ),
                            child: selected
                                ? destination.selectedIcon ?? destination.icon
                                : destination.icon,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeInOut,
                      style: TextStyle(
                        color: selected
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.1,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                      child: Text(
                        destination.label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FeedPage extends StatefulWidget {
  const FeedPage({
    required this.spots,
    required this.stories,
    required this.saved,
    required this.isGuest,
    required this.onRequestRegistration,
    required this.greetingName,
    required this.canAddStory,
    required this.onSave,
    required this.onLike,
    required this.onShare,
    required this.onOpen,
    required this.onOpenStory,
    required this.onAddStory,
    required this.onOpenTips,
    required this.onExplore,
    required this.onNotifications,
    super.key,
  });

  final List<Spot> spots;
  final List<Story> stories;
  final Set<String> saved;
  final bool isGuest;
  final ValueChanged<bool> onRequestRegistration;
  final String greetingName;
  final bool canAddStory;
  final ValueChanged<Spot> onSave;
  final ValueChanged<Spot> onLike;
  final ValueChanged<Spot> onShare;
  final ValueChanged<Spot> onOpen;
  final ValueChanged<Story> onOpenStory;
  final VoidCallback onAddStory;
  final ValueChanged<Spot> onOpenTips;
  final VoidCallback onExplore;
  final VoidCallback onNotifications;

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  int _category = 0;

  @override
  Widget build(BuildContext context) {
    final stories = widget.stories;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isWebWide = screenWidth >= 900;
    final horizontal = isWebWide ? 32.0 : screenWidth >= 700 ? 28.0 : 20.0;
    final feedSpots = widget.spots.where((spot) {
      if (_category == 2) {
        return spot.category.toLowerCase().contains('kuliner');
      }
      if (_category == 3) {
        return spot.category.toLowerCase().contains('alam') ||
            spot.category.toLowerCase().contains('air');
      }
      return true;
    }).toList();

    return LenisScroll(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: isWebWide ? 784 : double.infinity,
          ),
          child: CustomScrollView(
        primary: true,
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              isWebWide ? 32 : 16,
              horizontal,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              'Halo,',
                              style: TextStyle(
                                fontFamily: 'serif',
                                fontSize: isWebWide ? 28 : 22,
                                height: 1,
                                fontWeight: FontWeight.w600,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                widget.greetingName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: isWebWide ? 28 : 22,
                                  height: 1,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Jelajahi pesona Luak Limopuluah',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: isWebWide ? 14 : 13,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      minimumSize: const Size(48, 48),
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                    ),
                    tooltip: 'Cari tempat',
                    onPressed: widget.onExplore,
                    icon: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.search_rounded,
                        size: 22,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (widget.isGuest && screenWidth < 700)
                    SizedBox(
                      height: 36,
                      child: FilledButton(
                        onPressed: () => widget.onRequestRegistration(false),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: const Text('Masuk'),
                      ),
                    )
                  else
                    IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        minimumSize: const Size(48, 48),
                        padding: EdgeInsets.zero,
                        shape: const CircleBorder(),
                      ),
                      tooltip: 'Notifikasi',
                      onPressed: widget.onNotifications,
                      icon: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.notifications_none_rounded,
                          size: 22,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontal,
              widget.isGuest && !isWebWide ? 16 : isWebWide ? 24 : 20,
              horizontal,
              widget.isGuest && !isWebWide ? 12 : 0,
            ),
            sliver: SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _filterChip('Untuk Anda', 0),
                    const SizedBox(width: 8),
                    _filterChip('Terbaru', 1),
                    const SizedBox(width: 8),
                    _filterChip('Kuliner Autentik', 2),
                    const SizedBox(width: 8),
                    _filterChip('Spot Alam', 3),
                  ],
                ),
              ),
            ),
          ),
          if (!widget.isGuest && (stories.isNotEmpty || widget.canAddStory)) ...[
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontal,
                isWebWide ? 32 : 24,
                horizontal,
                isWebWide ? 16 : 12,
              ),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Text(
                      'Cerita di sekitar',
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: isWebWide ? 176 : 156,
                child: ListView.separated(
                  padding: EdgeInsets.symmetric(horizontal: horizontal),
                  scrollDirection: Axis.horizontal,
                  itemCount: stories.length + (widget.canAddStory ? 1 : 0),
                  separatorBuilder: (context, index) =>
                      const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    if (widget.canAddStory && index == 0) {
                      return _AddStoryCard(
                        onTap: widget.onAddStory,
                        wide: isWebWide,
                      );
                    }
                    final storyIndex = index - (widget.canAddStory ? 1 : 0);
                    final story = stories[storyIndex];
                    return _StoryCard(
                      creatorName: story.creatorName,
                      creatorAvatar: story.creatorAvatar,
                      createdAt: story.createdAt,
                      image: story.image,
                      isNew: storyIndex == 0,
                      wide: isWebWide,
                      onTap: () => widget.onOpenStory(story),
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: isWebWide ? 32 : 24),
            ),
          ],
          if (feedSpots.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Center(
                  child: Text('Belum ada spot untuk kategori ini.'),
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => Padding(
                  padding: EdgeInsets.only(bottom: isWebWide ? 24 : 16),
                  child: _Reveal(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isWebWide ? 720 : 680,
                        ),
                        child: _FeedPost(
                          spot: feedSpots[index],
                          isSaved: widget.saved.contains(feedSpots[index].id),
                          isGuest: widget.isGuest,
                          onSave: () => widget.isGuest
                              ? _showGuestActionPrompt(
                                  context,
                                  'Masuk untuk menyimpan tempat ini',
                                  widget.onRequestRegistration,
                                )
                              : widget.onSave(feedSpots[index]),
                          onLike: () => widget.isGuest
                              ? _showGuestActionPrompt(
                                  context,
                                  'Masuk untuk menyukai tempat ini',
                                  widget.onRequestRegistration,
                                )
                              : widget.onLike(feedSpots[index]),
                          onShare: () => widget.onShare(feedSpots[index]),
                          onOpen: () => widget.onOpen(feedSpots[index]),
                          onTips: () => widget.isGuest
                              ? _showGuestActionPrompt(
                                  context,
                                  'Masuk untuk melihat dan menulis komentar',
                                  widget.onRequestRegistration,
                                )
                              : widget.onOpenTips(feedSpots[index]),
                        ),
                      ),
                    ),
                  ),
                ),
                childCount: feedSpots.length,
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(height: widget.isGuest && !isWebWide ? 72 : 12),
          ),
        ],
          ),
        ),
      ),
    );
  }

  Widget _filterChip(String label, int index) {
    final selected = _category == index;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
        height: MediaQuery.sizeOf(context).width >= 900 ? 40 : 36,
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => setState(() => _category = index),
        backgroundColor: scheme.surface,
        selectedColor: scheme.primary,
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
        ),
        labelStyle: TextStyle(
          color: selected ? scheme.onPrimary : scheme.onSurface,
          fontWeight: FontWeight.w500,
          fontSize: MediaQuery.sizeOf(context).width >= 900 ? 14 : 13,
        ),
        showCheckmark: false,
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width >= 900 ? 16 : 12,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        visualDensity: VisualDensity.standard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}

class _EngagementButton extends StatelessWidget {
  const _EngagementButton({
    required this.icon,
    required this.count,
    required this.tooltip,
    required this.onPressed,
    this.compact = false,
    this.hideZeroCount = false,
    this.color,
  });

  final IconData icon;
  final int count;
  final String tooltip;
  final VoidCallback onPressed;
  final bool compact;
  final bool hideZeroCount;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: tooltip,
          visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
          onPressed: onPressed,
          icon: Icon(icon, size: 24, color: color ?? scheme.onSurface),
        ),
        if (!hideZeroCount || count != 0) ...[
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        const SizedBox(width: 20),
      ],
    );
  }
}

class _FeedPost extends StatelessWidget {
  const _FeedPost({
    required this.spot,
    required this.isSaved,
    required this.isGuest,
    required this.onSave,
    required this.onLike,
    required this.onShare,
    required this.onOpen,
    required this.onTips,
  });

  final Spot spot;
  final bool isSaved;
  final bool isGuest;
  final VoidCallback onSave;
  final VoidCallback onLike;
  final VoidCallback onShare;
  final VoidCallback onOpen;
  final VoidCallback onTips;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 700;
    final isWebWide = screenWidth >= 900;
    final isGuestMobile = isGuest && isCompact;
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: EdgeInsets.zero,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(isCompact ? 0 : 20),
        border: isCompact ? null : Border.all(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.fromLTRB(
              isWebWide ? 16 : 12,
              isGuestMobile || isWebWide ? 20 : 3,
              isWebWide ? 16 : 10,
              isGuestMobile || isWebWide ? 20 : 3,
            ),
            leading: CircleAvatar(
              radius: isWebWide ? 22 : 20,
              backgroundColor: scheme.secondaryContainer,
              child: Icon(Icons.person, color: scheme.primary, size: 20),
            ),
            title: Row(
              children: [
                Flexible(
                  child: Text(
                    spot.creatorName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: isWebWide ? 16 : 15,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.verified, color: scheme.primary, size: 15),
              ],
            ),
            subtitle: Text(
              '@${spot.creatorUsername} · ${spot.area}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: isWebWide ? 13 : 12,
                color: scheme.onSurfaceVariant,
              ),
            ),
            trailing: PopupMenuButton<String>(
              tooltip: 'Opsi spot',
              icon: const Icon(Icons.more_horiz_rounded),
              offset: const Offset(0, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 8,
              onSelected: (action) {
                switch (action) {
                  case 'detail':
                    onOpen();
                  case 'save':
                    onSave();
                  case 'share':
                    onShare();
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem<String>(
                  value: 'detail',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.open_in_new_rounded, size: 20),
                    title: Text('Lihat detail spot'),
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'save',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.bookmark_rounded,
                      size: 20,
                      color: isSaved ? scheme.primary : null,
                    ),
                    title: Text(
                      isSaved ? 'Hapus dari tersimpan' : 'Simpan spot',
                    ),
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'share',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.share_rounded, size: 20),
                    title: Text('Bagikan spot'),
                  ),
                ),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: isWebWide ? 16 / 9 : isGuestMobile ? 1 : 4 / 5,
            child: _SpotMediaCarousel(
              media: spot.media,
              fallbackImage: spot.image,
              onOpen: onOpen,
            ),
          ),
          Padding(
            padding: isGuestMobile
                ? const EdgeInsets.fromLTRB(20, 20, 20, 16)
                : const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 48,
                  child: Row(
                  children: [
                    _EngagementButton(
                      icon: spot.likedByMe
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: spot.likedByMe
                          ? const Color(0xFFE05252)
                          : scheme.onSurface,
                      count: spot.likeCount,
                      tooltip: spot.likedByMe ? 'Batal suka' : 'Suka',
                      compact: isGuestMobile,
                      hideZeroCount: isGuestMobile,
                      onPressed: onLike,
                    ),
                    _EngagementButton(
                      icon: Icons.chat_bubble_outline_rounded,
                      count: spot.tipCount,
                      tooltip: 'Komentar dan tips',
                      compact: isGuestMobile,
                      hideZeroCount: isGuestMobile,
                      onPressed: onTips,
                    ),
                    _EngagementButton(
                      icon: Icons.ios_share_rounded,
                      count: spot.shareCount,
                      tooltip: 'Bagikan spot',
                      compact: isGuestMobile,
                      hideZeroCount: isGuestMobile,
                      onPressed: onShare,
                    ),
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: onSave,
                      icon: Icon(
                        isSaved ? Icons.bookmark : Icons.bookmark_border,
                        color: isSaved ? scheme.primary : scheme.onSurface,
                      ),
                    ),
                  ],
                  ),
                ),
                SizedBox(height: isGuestMobile ? 16 : 4),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: spot.name,
                        style: TextStyle(
                          fontSize: isGuestMobile ? 15 : 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(text: ' ${spot.description}'),
                    ],
                  ),
                  maxLines: isGuestMobile ? 2 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.45),
                ),
                if (!isGuestMobile) ...[
                  const SizedBox(height: 9),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton(
                          onPressed: onTips,
                          style: TextButton.styleFrom(
                            minimumSize: Size.zero,
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            spot.tipCount == 0
                                ? 'Tulis tips pertama'
                                : 'Lihat semua ${spot.tipCount} tips warga',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        spot.area,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    Text(
                      _timeAgo(spot.createdAt),
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotMediaCarousel extends StatefulWidget {
  const _SpotMediaCarousel({
    required this.media,
    required this.fallbackImage,
    required this.onOpen,
  });

  final List<SpotMedia> media;
  final String fallbackImage;
  final VoidCallback onOpen;

  @override
  State<_SpotMediaCarousel> createState() => _SpotMediaCarouselState();
}

class _SpotMediaCarouselState extends State<_SpotMediaCarousel> {
  var _pageIndex = 0;

  @override
  void didUpdateWidget(covariant _SpotMediaCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pageIndex >= widget.media.length) _pageIndex = 0;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.media.isEmpty) {
      return GestureDetector(
        onTap: widget.onOpen,
        child: _NetworkPhoto(image: widget.fallbackImage),
      );
    }

    final scheme = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          key: ValueKey(widget.media.map((item) => item.url).join('|')),
          itemCount: widget.media.length,
          onPageChanged: (index) => setState(() => _pageIndex = index),
          itemBuilder: (context, index) {
            final item = widget.media[index];
            if (item.isVideo) {
              return index == _pageIndex
                  ? _SpotVideo(url: item.url)
                  : const ColoredBox(color: Colors.black);
            }
            return GestureDetector(
              onTap: widget.onOpen,
              child: _NetworkPhoto(image: item.url),
            );
          },
        ),
        if (widget.media.length > 1)
          Positioned(
            top: 12,
            right: 12,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Text(
                  '${_pageIndex + 1}/${widget.media.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        if (widget.media.length > 1)
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                widget.media.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: index == _pageIndex ? 16 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: index == _pageIndex
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
        if (widget.media[_pageIndex].isVideo)
          Positioned(
            top: 12,
            left: 12,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 15,
                    ),
                    SizedBox(width: 3),
                    Text(
                      'VIDEO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SpotVideo extends StatefulWidget {
  const _SpotVideo({required this.url});

  final String url;

  @override
  State<_SpotVideo> createState() => _SpotVideoState();
}

class _SpotVideoState extends State<_SpotVideo> {
  late final VideoPlayerController _controller;
  late final Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _initialization = _controller.initialize().then((_) {
      return _controller.setLooping(true);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    if (_controller.value.isPlaying) {
      await _controller.pause();
    } else {
      await _controller.play();
    }
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: Colors.white70,
              size: 38,
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        final size = _controller.value.size;
        return Stack(
          alignment: Alignment.center,
          children: [
            if (size.width > 0 && size.height > 0)
              ClipRect(
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: size.width,
                    height: size.height,
                    child: VideoPlayer(_controller),
                  ),
                ),
              ),
            ValueListenableBuilder<VideoPlayerValue>(
              valueListenable: _controller,
              builder: (context, value, child) => IconButton.filled(
                onPressed: _togglePlayback,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.58),
                  foregroundColor: Colors.white,
                ),
                icon: Icon(
                  value.isPlaying
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                ),
                iconSize: 34,
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _SpotCameraCapturePage extends StatefulWidget {
  const _SpotCameraCapturePage({
    required this.cameras,
    required this.recordVideo,
  });

  final List<camera.CameraDescription> cameras;
  final bool recordVideo;

  @override
  State<_SpotCameraCapturePage> createState() => _SpotCameraCapturePageState();
}

class _SpotCameraCapturePageState extends State<_SpotCameraCapturePage> {
  late final camera.CameraController _controller;
  late final Future<void> _initialization;
  var _recording = false;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    final description = widget.cameras.firstWhere(
      (item) => item.lensDirection == camera.CameraLensDirection.back,
      orElse: () => widget.cameras.first,
    );
    _controller = camera.CameraController(
      description,
      camera.ResolutionPreset.medium,
      enableAudio: widget.recordVideo,
    );
    _initialization = _controller.initialize();
  }

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _capture() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.recordVideo && !_recording) {
        await _controller.startVideoRecording();
        if (mounted) {
          setState(() {
            _recording = true;
            _busy = false;
          });
        }
        return;
      }

      final file = widget.recordVideo
          ? await _controller.stopVideoRecording()
          : await _controller.takePicture();
      if (mounted) {
        Navigator.of(context).pop(
          SelectedSpotMedia.fromXFile(
            file,
            mimeTypeOverride: widget.recordVideo ? null : 'image/jpeg',
          ),
        );
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _busy = false);
        _showMessage(context, 'Kamera gagal mengambil media: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      title: Text(widget.recordVideo ? 'Rekam video' : 'Ambil foto'),
    ),
    body: FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Kamera tidak dapat dibuka.\n${snapshot.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            Center(child: camera.CameraPreview(_controller)),
            if (_recording)
              Positioned(
                top: 16,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.circle, color: Colors.red, size: 12),
                    const SizedBox(width: 8),
                    Text(
                      'MEREKAM',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              ),
            Positioned(
              bottom: 24,
              left: 0,
              right: 0,
              child: Center(
                child: widget.recordVideo
                    ? FilledButton.icon(
                        onPressed: _busy ? null : _capture,
                        style: FilledButton.styleFrom(
                          backgroundColor: _recording
                              ? Colors.red
                              : Theme.of(context).colorScheme.primary,
                          minimumSize: const Size(170, 52),
                        ),
                        icon: Icon(
                          _recording
                              ? Icons.stop_rounded
                              : Icons.fiber_manual_record_rounded,
                        ),
                        label: Text(_recording ? 'Selesai' : 'Mulai rekam'),
                      )
                    : IconButton.filled(
                        onPressed: _busy ? null : _capture,
                        style: IconButton.styleFrom(
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .primary,
                          foregroundColor: Colors.white,
                          fixedSize: const Size(68, 68),
                        ),
                        icon: const Icon(Icons.camera_alt_rounded, size: 30),
                      ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    required this.spots,
    required this.categories,
    required this.districts,
    required this.saved,
    required this.onSave,
    required this.onOpen,
    required this.onSubmitSpot,
    required this.canSuggestSpot,
    super.key,
  });

  final List<Spot> spots;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> districts;
  final Set<String> saved;
  final ValueChanged<Spot> onSave;
  final ValueChanged<Spot> onOpen;
  final Future<void> Function({
    required String name,
    required String slug,
    required String summary,
    required int districtId,
    required int categoryId,
    double? latitude,
    double? longitude,
    required List<SelectedSpotMedia> mediaFiles,
  })
  onSubmitSpot;
  final bool canSuggestSpot;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  String _category = 'Semua';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final categories = [
      'Semua',
      ...widget.categories.map((row) => jsonString(row['nama'])),
    ];
    final filtered = widget.spots.where((spot) {
      final matchesCategory =
          _category == 'Semua' || spot.category == _category;
      final matchesQuery = '${spot.name} ${spot.area}'.toLowerCase().contains(
        _query.toLowerCase(),
      );
      return matchesCategory && matchesQuery;
    }).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontal = constraints.maxWidth >= 700 ? 28.0 : 20.0;
        final columns = constraints.maxWidth >= 1080
            ? 4
            : constraints.maxWidth >= 760
            ? 3
            : 2;
        return LenisScroll(
          child: CustomScrollView(
            primary: true,
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizontal, 22, horizontal, 15),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Temukan pesona',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  'Luak Limopuluah',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (widget.canSuggestSpot)
                            TextButton.icon(
                              onPressed: _suggestSpot,
                              icon: const Icon(
                                Icons.add_location_alt_outlined,
                                size: 18,
                              ),
                              label: const Text('Usulkan Spot'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        onChanged: (value) => setState(() => _query = value),
                        decoration: InputDecoration(
                          hintText: 'Cari nama tempat atau kecamatan',
                          prefixIcon: Icon(Icons.search, color: scheme.primary),
                          filled: true,
                          fillColor: scheme.surface,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 14,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: scheme.outlineVariant,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: scheme.outlineVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 43,
                  child: ListView.separated(
                    padding: EdgeInsets.symmetric(horizontal: horizontal),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final category = categories[index];
                      final selected = _category == category;
                      return ChoiceChip(
                        label: Text(category),
                        selected: selected,
                        onSelected: (_) => setState(() => _category = category),
                        showCheckmark: false,
                        backgroundColor: scheme.surfaceContainerLow,
                        selectedColor: scheme.primary,
                        side: BorderSide(
                          color: selected
                              ? scheme.primary
                              : scheme.outlineVariant,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected ? scheme.onPrimary : scheme.onSurface,
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (widget.spots.isNotEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(horizontal, 20, horizontal, 15),
                  sliver: SliverToBoxAdapter(
                    child: _CuratedBanner(
                      image: widget.spots.first.image,
                      onTap: () => widget.onOpen(widget.spots.first),
                    ),
                  ),
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(horizontal, 0, horizontal, 12),
                sliver: SliverToBoxAdapter(
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Spot pilihan',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      Text(
                        '${filtered.length} tempat',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (filtered.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('Belum ada tempat yang cocok.')),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    horizontal - 4,
                    0,
                    horizontal - 4,
                    20,
                  ),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: columns >= 3 ? 0.82 : 0.72,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _Reveal(
                        delay: Duration(milliseconds: index.clamp(0, 5) * 45),
                        child: _SpotCard(
                          spot: filtered[index],
                          isSaved: widget.saved.contains(filtered[index].id),
                          onSave: () => widget.onSave(filtered[index]),
                          onTap: () => widget.onOpen(filtered[index]),
                        ),
                      ),
                      childCount: filtered.length,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _suggestSpot() async {
    if (!widget.canSuggestSpot) return;
    if (widget.categories.isEmpty || widget.districts.isEmpty) {
      _showMessage(context, 'Data kategori atau kecamatan belum tersedia.');
      return;
    }

    final formKey = GlobalKey<FormState>();
    final name = TextEditingController();
    final summary = TextEditingController();
    final latitude = TextEditingController();
    final longitude = TextEditingController();
    final googleMapsLink = TextEditingController();
    final selectedMedia = <SelectedSpotMedia>[];
    var showManualCoordinates = false;
    var categoryId = (widget.categories.first['id'] as num).toInt();
    var districtId = (widget.districts.first['id'] as num).toInt();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> pickSpotMedia(
            Future<List<SelectedSpotMedia>> Function() pick,
          ) async {
            try {
              final files = await pick();
              if (!context.mounted || files.isEmpty) return;
              if (selectedMedia.length + files.length > 10) {
                _showMessage(
                  context,
                  'Maksimal 10 foto atau video per postingan.',
                );
                return;
              }
              setDialogState(() => selectedMedia.addAll(files));
            } on Exception catch (error) {
              if (context.mounted) {
                final message = kIsWeb
                    ? 'Media gagal dibuka. Untuk kamera, izinkan akses kamera dan gunakan situs HTTPS atau localhost. Detail: $error'
                    : 'Media gagal dipilih: $error';
                _showMessage(context, message);
              }
            }
          }

          Future<void> pickFromGallery() => pickSpotMedia(() async {
            final picker = ImagePicker();
            final remaining = 10 - selectedMedia.length;
            if (remaining == 1) {
              final picked = await picker.pickMedia();
              return picked == null
                  ? []
                  : [SelectedSpotMedia.fromXFile(picked)];
            }
            final picked = await picker.pickMultipleMedia(limit: remaining);
            return picked.map(SelectedSpotMedia.fromXFile).toList();
          });

          Future<void> pickPhotoFromCamera() => pickSpotMedia(() async {
            final picked = await _openSpotCamera(context, recordVideo: false);
            return picked == null ? [] : [picked];
          });

          Future<void> recordVideoFromCamera() => pickSpotMedia(() async {
            final picked = await _openSpotCamera(context, recordVideo: true);
            return picked == null ? [] : [picked];
          });

          Future<void> pickFromDeviceFiles() => pickSpotMedia(() async {
            final picked = await FilePicker.pickFiles(type: FileType.media);
            return picked.map(SelectedSpotMedia.fromPlatformFile).toList();
          });

          void selectMediaSource(
            BuildContext pickerContext,
            Future<void> Function() pick,
          ) {
            unawaited(pick());
            Navigator.pop(pickerContext);
          }

          void openMediaSourcePicker() {
            unawaited(
              showModalBottomSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (pickerContext) => SafeArea(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        leading: const Icon(Icons.photo_library_outlined),
                        title: const Text('Galeri foto/video'),
                        subtitle: const Text('Pilih beberapa media sekaligus'),
                        onTap: () =>
                            selectMediaSource(pickerContext, pickFromGallery),
                      ),
                      ListTile(
                        leading: const Icon(Icons.photo_camera_outlined),
                        title: const Text('Ambil foto'),
                        onTap: () => selectMediaSource(
                          pickerContext,
                          pickPhotoFromCamera,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.videocam_outlined),
                        title: const Text('Rekam video'),
                        onTap: () => selectMediaSource(
                          pickerContext,
                          recordVideoFromCamera,
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.folder_open_outlined),
                        title: const Text('File perangkat'),
                        subtitle: const Text(
                          'Pilih dari penyimpanan perangkat',
                        ),
                        onTap: () => selectMediaSource(
                          pickerContext,
                          pickFromDeviceFiles,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            );
          }

          final canAddMedia = selectedMedia.length < 10;

          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
            contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
            actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
            title: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Usulkan spot wisata'),
                SizedBox(height: 5),
                Text(
                  'Bantu tambahkan tempat menarik di sekitar kamu.',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: 460,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: name,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Nama spot',
                        ),
                        validator: (value) => (value?.trim().isEmpty ?? true)
                            ? 'Nama wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: summary,
                        maxLength: 1000,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Ringkasan editorial',
                        ),
                        validator: (value) => (value?.trim().isEmpty ?? true)
                            ? 'Ringkasan wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            OutlinedButton.icon(
                              onPressed: canAddMedia
                                  ? openMediaSourcePicker
                                  : null,
                              icon: const Icon(Icons.perm_media_outlined),
                              label: const Text('Pilih foto/video'),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Dari galeri, kamera, atau file perangkat',
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${selectedMedia.length}/10 foto atau video dipilih',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (selectedMedia.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ...List.generate(selectedMedia.length, (index) {
                          final file = selectedMedia[index];
                          final size = file.sizeBytes;
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              file.isVideo
                                  ? Icons.videocam_outlined
                                  : Icons.image_outlined,
                            ),
                            title: Text(
                              file.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              size == null
                                  ? 'Ukuran tidak diketahui'
                                  : '${(size / (1024 * 1024)).toStringAsFixed(1)} MB',
                            ),
                            trailing: IconButton(
                              tooltip: 'Hapus media',
                              visualDensity: VisualDensity.compact,
                              onPressed: () {
                                setDialogState(
                                  () => selectedMedia.removeAt(index),
                                );
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 14),
                      DropdownButtonFormField<int>(
                        initialValue: categoryId,
                        decoration: const InputDecoration(
                          labelText: 'Kategori spot',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                        items: widget.categories
                            .map(
                              (row) => DropdownMenuItem(
                                value: (row['id'] as num).toInt(),
                                child: Text(jsonString(row['nama'])),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => categoryId = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<int>(
                        initialValue: districtId,
                        decoration: const InputDecoration(
                          labelText: 'Kecamatan',
                          prefixIcon: Icon(Icons.location_city_outlined),
                        ),
                        items: widget.districts
                            .map(
                              (row) => DropdownMenuItem(
                                value: (row['id'] as num).toInt(),
                                child: Text(jsonString(row['nama'])),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => districtId = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 46),
                        ),
                        onPressed: () async {
                          final coordinates = await _pickSpotCoordinates(
                            context,
                            initialLatitude: double.tryParse(latitude.text),
                            initialLongitude: double.tryParse(longitude.text),
                          );
                          if (!context.mounted || coordinates == null) return;
                          setDialogState(() {
                            latitude.text = coordinates.latitude.toString();
                            longitude.text = coordinates.longitude.toString();
                            googleMapsLink.clear();
                          });
                        },
                        icon: const Icon(Icons.add_location_alt_outlined),
                        label: Text(
                          latitude.text.trim().isEmpty
                              ? 'Pilih titik lokasi di peta'
                              : 'Ubah titik lokasi di peta',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          onPressed: () async {
                            final query = name.text.trim().isEmpty
                                ? 'tempat wisata Payakumbuh Lima Puluh Kota'
                                : name.text.trim();
                            final uri = Uri.https(
                              'www.google.com',
                              '/maps/search/',
                              {'api': '1', 'query': '$query, Sumatera Barat'},
                            );
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Cari tempat di Google Maps'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: googleMapsLink,
                        decoration: const InputDecoration(
                          labelText: 'Tautan Google Maps',
                          hintText: 'Tempel tautan lokasi dari Google Maps',
                          prefixIcon: Icon(Icons.link_rounded),
                        ),
                        onChanged: (value) {
                          final coordinates = _coordinatesFromMapsLink(value);
                          if (coordinates != null) {
                            latitude.text = coordinates.latitude.toString();
                            longitude.text = coordinates.longitude.toString();
                            setDialogState(() {});
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      if (_coordinatesFromMapsLink(googleMapsLink.text) != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Lokasi berhasil diambil dari tautan Google Maps.',
                                  style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        childrenPadding: const EdgeInsets.only(bottom: 4),
                        shape: const Border(),
                        collapsedShape: const Border(),
                        initiallyExpanded: showManualCoordinates,
                        onExpansionChanged: (expanded) => setDialogState(
                          () => showManualCoordinates = expanded,
                        ),
                        title: const Text(
                          'Lokasi belum tersedia di Google Maps?',
                        ),
                        subtitle: const Text(
                          'Masukkan koordinat secara manual',
                        ),
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: latitude,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Latitude',
                                  ),
                                  validator: (value) =>
                                      _coordinateValidator(value, -90, 90),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  controller: longitude,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                  decoration: const InputDecoration(
                                    labelText: 'Longitude',
                                  ),
                                  validator: (value) =>
                                      _coordinateValidator(value, -180, 180),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    if (latitude.text.trim().isEmpty !=
                        longitude.text.trim().isEmpty) {
                      _showMessage(
                        context,
                        'Isi latitude dan longitude bersama-sama.',
                      );
                      return;
                    }
                    Navigator.pop(context, true);
                  }
                },
                child: const Text('Kirim untuk verifikasi'),
              ),
            ],
          );
        },
      ),
    );

    if (result == true) {
      if (googleMapsLink.text.trim().isNotEmpty &&
          _coordinatesFromMapsLink(googleMapsLink.text) == null) {
        final coordinates = await _resolveMapsLink(googleMapsLink.text);
        if (coordinates != null) {
          latitude.text = coordinates.latitude.toString();
          longitude.text = coordinates.longitude.toString();
        } else if (mounted) {
          _showMessage(
            context,
            'Link Google Maps belum bisa dibaca. Gunakan link lengkap atau isi koordinat manual.',
          );
          name.dispose();
          summary.dispose();
          latitude.dispose();
          longitude.dispose();
          googleMapsLink.dispose();
          return;
        }
      }
      final spotName = name.text.trim();
      final slugBase = spotName
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-|-$'), '');
      final slug = slugBase.isEmpty
          ? 'spot-${DateTime.now().millisecondsSinceEpoch}'
          : slugBase;
      try {
        await widget.onSubmitSpot(
          name: spotName,
          slug: slug,
          summary: summary.text.trim(),
          districtId: districtId,
          categoryId: categoryId,
          latitude: double.tryParse(latitude.text.trim()),
          longitude: double.tryParse(longitude.text.trim()),
          mediaFiles: List.unmodifiable(selectedMedia),
        );
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Usulan gagal dikirim: $error');
      }
    }

    name.dispose();
    summary.dispose();
    latitude.dispose();
    longitude.dispose();
    googleMapsLink.dispose();
  }

  String? _coordinateValidator(String? value, double minimum, double maximum) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final coordinate = double.tryParse(text);
    if (coordinate == null || coordinate < minimum || coordinate > maximum) {
      return 'Koordinat tidak valid';
    }
    return null;
  }
}

class _CuratedBanner extends StatelessWidget {
  const _CuratedBanner({required this.image, required this.onTap});

  final String image;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 155,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: scheme.primary,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _NetworkPhoto(image: image),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.65),
                    Colors.black.withValues(alpha: 0.05),
                  ],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _tag(
                    'KURASI BULAN INI',
                    scheme.secondaryContainer,
                    scheme.onSecondaryContainer,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sudut paling estetik\nLembah Harau',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotCard extends StatelessWidget {
  const _SpotCard({
    required this.spot,
    required this.isSaved,
    required this.onSave,
    required this.onTap,
  });

  final Spot spot;
  final bool isSaved;
  final VoidCallback onSave;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionCard(
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _NetworkPhoto(image: spot.image),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: onSave,
                          icon: Icon(
                            isSaved ? Icons.bookmark : Icons.bookmark_border,
                            size: 19,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: _tag(
                        spot.category == 'Kuliner Legendaris'
                            ? 'KULINER'
                            : 'ALAM',
                        Colors.white.withValues(alpha: 0.94),
                        _forest,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      spot.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(
                            spot.area,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(Icons.verified, size: 13, color: scheme.primary),
                        const SizedBox(width: 3),
                        Text(
                          'Terverifikasi',
                          style: TextStyle(
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NearbyPage extends StatelessWidget {
  const NearbyPage({required this.spots, required this.onOpen, super.key});

  final List<Spot> spots;
  final ValueChanged<Spot> onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LenisScroll(
      child: CustomScrollView(
        primary: true,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 15),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Jelajahi sekitar',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  Text(
                    'Peta Spot',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: Container(
                height: 325,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _InteractiveSpotMap(spots: spots, onOpen: onOpen),
                    if (spots.isNotEmpty)
                      Positioned(
                        left: 13,
                        top: 13,
                        child: FilledButton.icon(
                          onPressed: () =>
                              _openGoogleMaps(context, spots.first),
                          icon: const Icon(Icons.map_outlined, size: 18),
                          label: const Text('Buka Google Maps'),
                          style: FilledButton.styleFrom(
                            backgroundColor: scheme.surface,
                            foregroundColor: scheme.primary,
                          ),
                        ),
                      ),
                    if (spots.isEmpty)
                      Center(
                        child: Text(
                          'Belum ada spot terverifikasi',
                          style: TextStyle(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    Positioned(
                      right: 13,
                      bottom: 13,
                      child: FloatingActionButton.small(
                        heroTag: 'current-location',
                        backgroundColor: scheme.surface,
                        foregroundColor: scheme.primary,
                        onPressed: () =>
                            _showMessage(context, 'Lokasi Payakumbuh dipilih'),
                        child: const Icon(Icons.my_location),
                      ),
                    ),
                    Positioned(
                      left: 13,
                      right: 70,
                      bottom: 13,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              color: scheme.primary,
                              size: 18,
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                'Payakumbuh & Lima Puluh Kota',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.tune,
                              color: scheme.onSurfaceVariant,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 23, 20, 12),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Spot populer dekat sini',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    'Lihat peta',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _NearbyTile(
                spot: spots[index],
                rank: index + 1,
                onTap: () => onOpen(spots[index]),
              ),
              childCount: spots.length < 4 ? spots.length : 4,
            ),
          ),
        ],
      ),
    );
  }
}

class _InteractiveSpotMap extends StatefulWidget {
  const _InteractiveSpotMap({required this.spots, required this.onOpen});

  final List<Spot> spots;
  final ValueChanged<Spot> onOpen;

  @override
  State<_InteractiveSpotMap> createState() => _InteractiveSpotMapState();
}

class _InteractiveSpotMapState extends State<_InteractiveSpotMap> {
  final _mapController = MapController();

  static const _defaultCenter = LatLng(-0.2299, 100.6320);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mappedSpots = widget.spots
        .where((spot) => spot.latitude != null && spot.longitude != null)
        .toList();
    final center = mappedSpots.isNotEmpty
        ? LatLng(
            mappedSpots.map((spot) => spot.latitude!).reduce((a, b) => a + b) /
                mappedSpots.length,
            mappedSpots.map((spot) => spot.longitude!).reduce((a, b) => a + b) /
                mappedSpots.length,
          )
        : _defaultCenter;

    final zoom = mappedSpots.length > 2 ? 10.8 : 12.2;
    return Stack(
      fit: StackFit.expand,
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: zoom,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              maxZoom: 19,
              userAgentPackageName: 'com.luakexplorer.wisata_paliko',
            ),
            MarkerLayer(
              markers: mappedSpots
                  .map(
                    (spot) => Marker(
                      point: LatLng(spot.latitude!, spot.longitude!),
                      width: 170,
                      height: 76,
                      child: GestureDetector(
                        onTap: () => widget.onOpen(spot),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.surface,
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: scheme.outlineVariant,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x26000000),
                                    blurRadius: 9,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.place_rounded,
                                    color: scheme.primary,
                                    size: 15,
                                  ),
                                  const SizedBox(width: 5),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 120,
                                    ),
                                    child: Text(
                                      spot.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: scheme.onSurface,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.location_on_rounded,
                              color: scheme.primary,
                              size: 30,
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const RichAttributionWidget(
              alignment: AttributionAlignment.bottomRight,
              attributions: [
                TextSourceAttribution('© OpenStreetMap contributors'),
              ],
            ),
          ],
        ),
        Positioned(
          top: 13,
          right: 13,
          child: Material(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(14),
            elevation: 5,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Perbesar peta',
                  onPressed: () => _mapController.move(
                    _mapController.camera.center,
                    _mapController.camera.zoom + 1,
                  ),
                  icon: Icon(Icons.add_rounded, color: scheme.primary),
                ),
                const Divider(height: 1, indent: 10, endIndent: 10),
                IconButton(
                  tooltip: 'Perkecil peta',
                  onPressed: () => _mapController.move(
                    _mapController.camera.center,
                    _mapController.camera.zoom - 1,
                  ),
                  icon: Icon(Icons.remove_rounded, color: scheme.primary),
                ),
                const Divider(height: 1, indent: 10, endIndent: 10),
                IconButton(
                  tooltip: 'Tampilkan semua spot',
                  onPressed: () => _mapController.move(center, zoom),
                  icon: Icon(
                    Icons.center_focus_strong_rounded,
                    color: scheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (mappedSpots.isEmpty)
          const Center(
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(10),
                child: Text('Belum ada koordinat spot untuk ditampilkan.'),
              ),
            ),
          ),
      ],
    );
  }
}

class _NearbyTile extends StatelessWidget {
  const _NearbyTile({
    required this.spot,
    required this.rank,
    required this.onTap,
  });

  final Spot spot;
  final int rank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: MotionCard(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          width: 66,
                          height: 66,
                          child: _NetworkPhoto(image: spot.image),
                        ),
                      ),
                      Positioned(
                        left: 5,
                        top: 5,
                        child: Container(
                          width: 23,
                          height: 23,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.62),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.48),
                            ),
                          ),
                          child: Text(
                            rank.toString().padLeft(2, '0'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          spot.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_rounded,
                              size: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                spot.area,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            child: Text(
                              spot.category,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSecondaryContainer,
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 17,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuestProfilePage extends StatelessWidget {
  const _GuestProfilePage({required this.onSignUp, required this.onSignIn});

  final VoidCallback onSignUp;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LenisScroll(
      child: CustomScrollView(
        primary: true,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Profil',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.person_outline_rounded,
                            size: 38,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Jelajahi sebagai tamu',
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Daftar atau masuk untuk menyukai, menyimpan, membagikan, dan ikut berbagi cerita tentang spot wisata.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: onSignUp,
                            icon: const Icon(Icons.person_add_alt_1_rounded),
                            label: const Text('Daftar sekarang'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: onSignIn,
                            icon: const Icon(Icons.login_rounded),
                            label: const Text('Saya sudah punya akun'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SavedPage extends StatefulWidget {
  const SavedPage({
    required this.savedSpots,
    required this.collections,
    required this.publicCollections,
    required this.role,
    required this.onThemeModeChanged,
    required this.repository,
    required this.profileName,
    required this.username,
    required this.onOpen,
    required this.onOpenCollection,
    required this.onSignOut,
    required this.onRefresh,
    required this.onCreateCollection,
    super.key,
  });

  final List<Spot> savedSpots;
  final List<TravelCollection> collections;
  final List<TravelCollection> publicCollections;
  final AppRole role;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ExplorerRepository repository;
  final String profileName;
  final String username;
  final ValueChanged<Spot> onOpen;
  final ValueChanged<TravelCollection> onOpenCollection;
  final Future<void> Function() onSignOut;
  final Future<void> Function() onRefresh;
  final Future<void> Function({
    required String title,
    required String description,
    required bool isPublic,
  })
  onCreateCollection;

  @override
  State<SavedPage> createState() => _SavedPageState();
}

class _SavedPageState extends State<SavedPage> {
  int _view = 0;

  @override
  Widget build(BuildContext context) {
    return LenisScroll(
      child: CustomScrollView(
        primary: true,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 0),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Profil',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Muat ulang profil',
                    onPressed: widget.onRefresh,
                    icon: const Icon(Icons.refresh_rounded),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Keluar',
                    onPressed: widget.onSignOut,
                    style: IconButton.styleFrom(
                      foregroundColor: const Color(0xFFB1443C),
                      backgroundColor: const Color(0xFFFCEBE9),
                    ),
                    icon: const Icon(Icons.logout_rounded),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF164B2A), Color(0xFF2E7D4A)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x241B5E20),
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.07),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 29,
                              backgroundColor: Colors.white,
                              child: Text(
                                widget.profileName.trim().isEmpty
                                    ? 'P'
                                    : widget.profileName
                                          .trim()
                                          .substring(0, 1)
                                          .toUpperCase(),
                                style: const TextStyle(
                                  color: _forest,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.profileName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '@${widget.username}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFD8E9D8),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Text(
                            switch (widget.role) {
                              AppRole.admin => 'Administrator',
                              AppRole.kurator => 'Kurator',
                              AppRole.penjelajah => 'Penjelajah',
                            },
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 15),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  children: [
                    _Stat(
                      value: '${widget.savedSpots.length}',
                      label: 'Spot disimpan',
                    ),
                    Container(
                      width: 1,
                      height: 34,
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                    _Stat(
                      value: '${widget.collections.length}',
                      label: 'Koleksi saya',
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
            sliver: SliverToBoxAdapter(
              child: Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: SwitchListTile.adaptive(
                  value: Theme.of(context).brightness == Brightness.dark,
                  onChanged: (dark) => widget.onThemeModeChanged(
                    dark ? ThemeMode.dark : ThemeMode.light,
                  ),
                  secondary: Icon(
                    Theme.of(context).brightness == Brightness.dark
                        ? Icons.dark_mode_rounded
                        : Icons.light_mode_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  title: const Text('Mode gelap'),
                  subtitle: const Text('Sesuaikan tampilan aplikasi'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Simpan & koleksi',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _createCollection,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Buat koleksi'),
                  ),
                ],
              ),
            ),
          ),
          if (widget.role == AppRole.penjelajah)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              sliver: SliverToBoxAdapter(
                child: CuratorApplicationCard(repository: widget.repository),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 7, 16, 18),
            sliver: SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _viewChip('Spot disimpan', 0),
                    const SizedBox(width: 8),
                    _viewChip('Koleksi publik', 1),
                    const SizedBox(width: 8),
                    _viewChip('Koleksi saya', 2),
                  ],
                ),
              ),
            ),
          ),
          if (_view == 0)
            if (widget.savedSpots.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text('Spot tersimpan akan muncul di sini.'),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.72,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _SpotCard(
                      spot: widget.savedSpots[index],
                      isSaved: true,
                      onSave: () {},
                      onTap: () => widget.onOpen(widget.savedSpots[index]),
                    ),
                    childCount: widget.savedSpots.length,
                  ),
                ),
              )
          else if (_view == 1 && widget.publicCollections.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text('Belum ada koleksi publik.')),
            )
          else if (_view == 1)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              sliver: SliverList.builder(
                itemCount: widget.publicCollections.length,
                itemBuilder: (context, index) => _BoardCard(
                  key: ValueKey(widget.publicCollections[index].id),
                  collection: widget.publicCollections[index],
                  onShare: () =>
                      _shareCollection(widget.publicCollections[index]),
                  onTap: () =>
                      widget.onOpenCollection(widget.publicCollections[index]),
                ),
              ),
            )
          else if (widget.collections.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Text('Buat koleksi perjalanan pertama Anda.'),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              sliver: SliverList.builder(
                itemCount: widget.collections.length,
                itemBuilder: (context, index) => _BoardCard(
                  key: ValueKey(widget.collections[index].id),
                  collection: widget.collections[index],
                  isOwner: true,
                  onEdit: () => _editCollection(widget.collections[index]),
                  onDelete: () => _deleteCollection(widget.collections[index]),
                  onTap: () =>
                      widget.onOpenCollection(widget.collections[index]),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _editCollection(TravelCollection collection) async {
    final titleController = TextEditingController(text: collection.title);
    final descriptionController = TextEditingController(
      text: collection.description,
    );
    final formKey = GlobalKey<FormState>();
    var isPublic = collection.isPublic;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Edit koleksi'),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Judul'),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Judul wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Deskripsi'),
                ),
                const SizedBox(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isPublic,
                  title: const Text('Koleksi publik'),
                  onChanged: (value) => setDialogState(() => isPublic = value),
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      try {
        await widget.repository.updateCollection(
          collectionId: collection.id,
          title: titleController.text.trim(),
          description: descriptionController.text.trim(),
          isPublic: isPublic,
        );
        await widget.onRefresh();
        if (mounted) _showMessage(context, 'Koleksi berhasil diperbarui.');
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Koleksi gagal diperbarui: $error');
      }
    }
    titleController.dispose();
    descriptionController.dispose();
  }

  Future<void> _deleteCollection(TravelCollection collection) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus koleksi?'),
        content: Text(
          'Koleksi "${collection.title}" dan daftar spot di dalamnya akan dihapus. Data spot tidak ikut dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFC62828),
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.repository.deleteCollection(collection.id);
      await widget.onRefresh();
      if (mounted) _showMessage(context, 'Koleksi berhasil dihapus.');
    } on Exception catch (error) {
      if (mounted) _showMessage(context, 'Koleksi gagal dihapus: $error');
    }
  }

  Future<void> _shareCollection(TravelCollection collection) async {
    final description = collection.description.trim();
    final details = [
      '${collection.spotCount} spot pilihan',
      if (collection.duration.isNotEmpty) collection.duration,
    ].join(' · ');
    try {
      await SharePlus.instance.share(
        ShareParams(
          title: collection.title,
          text: [
            '🧭 Butuh ide jalan-jalan?',
            'Yuk, jelajahi koleksi "${collection.title}"!',
            if (description.isNotEmpty) ...['', description],
            '',
            '✨ $details',
            '',
            'Ajak temanmu, pilih destinasi favorit, dan mulai rencanakan petualangan berikutnya!',
            'Jangan lupa Like koleksi ini, ya!',
            'Unduh aplikasi Luak Explorer untuk menemukan lebih banyak inspirasi perjalanan!',
          ].join('\n'),
        ),
      );
    } on Exception catch (error) {
      if (mounted) _showMessage(context, 'Gagal membagikan koleksi: $error');
    }
  }

  Future<void> _createCollection() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    var isPublic = true;
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Buat koleksi'),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Judul'),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Judul wajib diisi'
                      : null,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descriptionController,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Deskripsi'),
                ),
                const SizedBox(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isPublic,
                  title: const Text('Koleksi publik'),
                  onChanged: (value) => setDialogState(() => isPublic = value),
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('Buat'),
            ),
          ],
        ),
      ),
    );

    if (result == true) {
      try {
        await widget.onCreateCollection(
          title: titleController.text.trim(),
          description: descriptionController.text.trim(),
          isPublic: isPublic,
        );
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Koleksi gagal dibuat: $error');
      }
    }
    titleController.dispose();
    descriptionController.dispose();
  }

  Widget _viewChip(String label, int index) {
    final selected = _view == index;
    final colors = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _view = index),
      showCheckmark: false,
      backgroundColor: colors.surfaceContainerLow,
      selectedColor: colors.secondaryContainer,
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
      ),
      labelStyle: TextStyle(
        color: selected ? colors.onSecondaryContainer : colors.onSurface,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class SpotDetailPage extends StatefulWidget {
  const SpotDetailPage({
    required this.spot,
    required this.isSaved,
    required this.role,
    required this.isGuest,
    required this.onRequestRegistration,
    required this.onSave,
    required this.repository,
    required this.onCollectionChanged,
    required this.onDataChanged,
    super.key,
  });

  final Spot spot;
  final bool isSaved;
  final AppRole role;
  final bool isGuest;
  final VoidCallback onRequestRegistration;
  final Future<bool> Function() onSave;
  final ExplorerRepository repository;
  final Future<void> Function() onCollectionChanged;
  final Future<void> Function() onDataChanged;

  @override
  State<SpotDetailPage> createState() => _SpotDetailPageState();
}

class _SpotDetailPageState extends State<SpotDetailPage> {
  late bool _isSaved;
  late Future<List<ExplorerTip>> _tips;
  late Future<SpotRatingSummary> _rating;
  bool _savingRating = false;

  @override
  void initState() {
    super.initState();
    _isSaved = widget.isSaved;
    _tips = widget.repository.getTips(widget.spot.id);
    _rating = widget.repository.getSpotRating(widget.spot.id);
  }

  Future<void> _saveSpot() async {
    final success = await widget.onSave();
    if (success && mounted) setState(() => _isSaved = !_isSaved);
  }

  Future<void> _rateSpot(int rating) async {
    if (widget.isGuest) {
      widget.onRequestRegistration();
      return;
    }
    if (_savingRating) return;
    setState(() => _savingRating = true);
    try {
      await widget.repository.rateSpot(spotId: widget.spot.id, rating: rating);
      if (!mounted) return;
      setState(() {
        _rating = widget.repository.getSpotRating(widget.spot.id);
        _savingRating = false;
      });
      _showMessage(context, 'Rating berhasil disimpan.');
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _savingRating = false);
        _showMessage(context, 'Rating gagal disimpan: $error');
      }
    }
  }

  Future<void> _reportSpot() async {
    if (widget.isGuest) {
      widget.onRequestRegistration();
      return;
    }
    final reason = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final submit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Laporkan spot'),
        contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
        actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reason,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'Alasan laporan'),
            validator: (value) => (value?.trim().length ?? 0) < 5
                ? 'Alasan minimal 5 karakter'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Kirim laporan'),
          ),
        ],
      ),
    );
    if (submit == true) {
      try {
        await widget.repository.createReport(
          targetType: 'spot',
          targetId: widget.spot.id,
          reason: reason.text.trim(),
        );
        if (mounted) _showMessage(context, 'Laporan berhasil dikirim.');
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Laporan gagal dikirim: $error');
      }
    }
    reason.dispose();
  }

  Future<void> _writeTip() async {
    if (widget.isGuest) {
      widget.onRequestRegistration();
      return;
    }
    final contentController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, _) => AlertDialog(
          title: const Text('Tulis tips warga'),
          contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: contentController,
                  maxLength: 500,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Tips pengalaman Anda',
                  ),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Tips tidak boleh kosong'
                      : null,
                ),
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(context, true);
                }
              },
              child: const Text('Kirim'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      try {
        await widget.repository.addTip(
          spotId: widget.spot.id,
          content: contentController.text.trim(),
        );
        if (mounted) {
          setState(() => _tips = widget.repository.getTips(widget.spot.id));
        }
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Tips gagal dikirim: $error');
      }
    }
    contentController.dispose();
  }

  Future<void> _addToCollection() async {
    if (widget.isGuest) {
      widget.onRequestRegistration();
      return;
    }
    try {
      final collections = await widget.repository.getMyCollections();
      if (!mounted) return;
      if (collections.isEmpty) {
        _showMessage(
          context,
          'Buat koleksi terlebih dahulu dari halaman Profil.',
        );
        return;
      }

      String selectedId = collections.first.id;
      final noteController = TextEditingController();
      final result = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Simpan ke koleksi'),
            contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedId,
                  decoration: const InputDecoration(labelText: 'Koleksi'),
                  items: collections
                      .map(
                        (collection) => DropdownMenuItem(
                          value: collection.id,
                          child: Text(collection.title),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedId = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Catatan kurator (opsional)',
                  ),
                ),
              ],
            ),
            actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      );
      if (result == true) {
        final curatorNote = noteController.text.trim();
        noteController.dispose();
        await widget.repository.addSpotToCollection(
          collectionId: selectedId,
          spotId: widget.spot.id,
          curatorNote: curatorNote.isEmpty ? null : curatorNote,
        );
        await widget.onCollectionChanged();
        if (mounted) _showMessage(context, 'Spot ditambahkan ke koleksi.');
      } else {
        noteController.dispose();
      }
    } on Exception catch (error) {
      if (mounted) _showMessage(context, 'Gagal menambahkan spot: $error');
    }
  }

  Future<void> _editSpot() async {
    final districts = await widget.repository.getDistricts();
    if (!mounted) return;
    final name = TextEditingController(text: widget.spot.name);
    final summary = TextEditingController(text: widget.spot.description);
    final latitude = TextEditingController(
      text: widget.spot.latitude?.toString(),
    );
    final longitude = TextEditingController(
      text: widget.spot.longitude?.toString(),
    );
    final googleMapsLink = TextEditingController();
    var districtId =
        widget.spot.districtId ??
        (districts.isEmpty ? null : (districts.first['id'] as num).toInt());
    Uint8List? imageBytes;
    String? imageName;
    var showManualCoordinates = false;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
          actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Edit spot'),
              SizedBox(height: 5),
              Text(
                'Perbarui informasi agar spot tetap akurat.',
                style: TextStyle(
                  color: _muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Nama spot',
                      prefixIcon: Icon(Icons.place_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: summary,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Ringkasan',
                      prefixIcon: Icon(Icons.notes_outlined),
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (districts.isNotEmpty)
                    DropdownButtonFormField<int>(
                      initialValue: districtId,
                      decoration: const InputDecoration(
                        labelText: 'Kecamatan',
                        prefixIcon: Icon(Icons.location_city_outlined),
                      ),
                      items: districts
                          .map(
                            (district) => DropdownMenuItem(
                              value: (district['id'] as num).toInt(),
                              child: Text(jsonString(district['nama'])),
                            ),
                          )
                          .toList(),
                      onChanged: (value) =>
                          setDialogState(() => districtId = value),
                    ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 46),
                    ),
                    onPressed: () async {
                      final coordinates = await _pickSpotCoordinates(
                        context,
                        initialLatitude: double.tryParse(latitude.text),
                        initialLongitude: double.tryParse(longitude.text),
                      );
                      if (!context.mounted || coordinates == null) return;
                      setDialogState(() {
                        latitude.text = coordinates.latitude.toString();
                        longitude.text = coordinates.longitude.toString();
                        googleMapsLink.clear();
                      });
                    },
                    icon: const Icon(Icons.add_location_alt_outlined),
                    label: Text(
                      latitude.text.trim().isEmpty
                          ? 'Pilih titik lokasi di peta'
                          : 'Ubah titik lokasi di peta',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      onPressed: () async {
                        final query = name.text.trim().isEmpty
                            ? widget.spot.name
                            : name.text.trim();
                        final uri = Uri.https(
                          'www.google.com',
                          '/maps/search/',
                          {'api': '1', 'query': '$query, Sumatera Barat'},
                        );
                        await launchUrl(
                          uri,
                          mode: LaunchMode.externalApplication,
                        );
                      },
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Cari lokasi di Google Maps'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: googleMapsLink,
                    decoration: const InputDecoration(
                      labelText: 'Tautan Google Maps',
                      hintText: 'Tempel tautan lokasi dari Google Maps',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                    onChanged: (value) {
                      final coordinates = _coordinatesFromMapsLink(value);
                      if (coordinates != null) {
                        latitude.text = coordinates.latitude.toString();
                        longitude.text = coordinates.longitude.toString();
                        setDialogState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_coordinatesFromMapsLink(googleMapsLink.text) != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            size: 16,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Lokasi berhasil diambil dari Google Maps.',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 24),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 4),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    initiallyExpanded: showManualCoordinates,
                    onExpansionChanged: (expanded) =>
                        setDialogState(() => showManualCoordinates = expanded),
                    title: const Text('Belum ada di Google Maps?'),
                    subtitle: const Text('Isi lokasi secara manual'),
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: latitude,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Latitude',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              controller: longitude,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                    signed: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Longitude',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 46),
                    ),
                    onPressed: widget.spot.media.length >= 10
                        ? null
                        : () async {
                            final picked = await FilePicker.pickFiles(
                              type: FileType.image,
                            );
                            final file = picked.isEmpty ? null : picked.first;
                            if (file != null) {
                              final bytes = await file.readAsBytes();
                              setDialogState(() {
                                imageBytes = bytes;
                                imageName = file.name;
                              });
                            }
                          },
                    icon: const Icon(Icons.image_outlined),
                    label: Text(
                      widget.spot.media.length >= 10
                          ? 'Batas 10 media tercapai'
                          : imageName ?? 'Ganti gambar',
                    ),
                  ),
                  if (widget.spot.media.length >= 10)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Hapus salah satu media sebelum menambahkan foto baru.',
                        style: TextStyle(color: _muted, fontSize: 12),
                      ),
                    ),
                  if (imageBytes != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.memory(
                        imageBytes!,
                        width: double.infinity,
                        height: 110,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (result == true &&
        googleMapsLink.text.trim().isNotEmpty &&
        _coordinatesFromMapsLink(googleMapsLink.text) == null) {
      final coordinates = await _resolveMapsLink(googleMapsLink.text);
      if (coordinates != null) {
        latitude.text = coordinates.latitude.toString();
        longitude.text = coordinates.longitude.toString();
      } else if (mounted) {
        _showMessage(
          context,
          'Link Google Maps belum bisa dibaca. Gunakan link lengkap atau isi koordinat manual.',
        );
      }
    }
    final latitudeValue = double.tryParse(latitude.text.trim());
    final longitudeValue = double.tryParse(longitude.text.trim());
    final coordinatesValid =
        (latitude.text.trim().isEmpty && longitude.text.trim().isEmpty) ||
        (latitudeValue != null &&
            longitudeValue != null &&
            latitudeValue >= -90 &&
            latitudeValue <= 90 &&
            longitudeValue >= -180 &&
            longitudeValue <= 180);
    if (result == true &&
        name.text.trim().isNotEmpty &&
        summary.text.trim().isNotEmpty &&
        coordinatesValid) {
      try {
        await widget.repository.updateSpotBasic(
          spotId: widget.spot.id,
          name: name.text.trim(),
          summary: summary.text.trim(),
          districtId: districtId,
          latitude: latitudeValue,
          longitude: longitudeValue,
        );
        if (imageBytes != null && imageName != null) {
          await widget.repository.uploadSpotMedia(
            spotId: widget.spot.id,
            bytes: imageBytes!,
            fileName: imageName!,
            contentType: 'image/*',
            mediaTypeId: 1,
          );
        }
        if (mounted) {
          _showMessage(
            context,
            'Spot diperbarui dan menunggu verifikasi ulang.',
          );
        }
        await widget.onDataChanged();
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Edit spot gagal: $error');
      }
    } else if (result == true && mounted) {
      _showMessage(
        context,
        'Nama, ringkasan, dan koordinat harus diisi dengan benar.',
      );
    }
    name.dispose();
    summary.dispose();
    latitude.dispose();
    longitude.dispose();
    googleMapsLink.dispose();
  }

  Future<void> _createStory() async {
    if (widget.isGuest) {
      widget.onRequestRegistration();
      return;
    }
    final title = TextEditingController();
    Uint8List? imageBytes;
    String? imageName;
    final expiresAt = DateTime.now().add(const Duration(hours: 24));
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 4),
          contentPadding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
          actionsPadding: const EdgeInsets.fromLTRB(20, 28, 20, 16),
          title: const Text('Buat cerita'),
          content: SizedBox(
            width: 430,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Judul cerita',
                    prefixIcon: Icon(Icons.edit_note_outlined),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                  ),
                  onPressed: () async {
                    final files = await FilePicker.pickFiles(
                      type: FileType.image,
                    );
                    final file = files.isEmpty ? null : files.first;
                    if (file != null) {
                      final bytes = await file.readAsBytes();
                      setDialogState(() {
                        imageBytes = bytes;
                        imageName = file.name;
                      });
                    }
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: Text(imageName ?? 'Pilih gambar cerita'),
                ),
                if (imageBytes != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(
                      imageBytes!,
                      width: double.infinity,
                      height: 140,
                      fit: BoxFit.cover,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const Text('Cerita akan tampil selama 24 jam.'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 46),
                padding: const EdgeInsets.symmetric(horizontal: 18),
              ),
              onPressed: imageBytes == null
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Posting cerita'),
            ),
          ],
        ),
      ),
    );
    if (result == true &&
        title.text.trim().isNotEmpty &&
        imageBytes != null &&
        imageName != null) {
      try {
        final url = await widget.repository.uploadStoryMedia(
          spotId: widget.spot.id,
          bytes: imageBytes!,
          fileName: imageName!,
          contentType: 'image/jpeg',
        );
        await widget.repository.createStory(
          spotId: widget.spot.id,
          title: title.text.trim(),
          mediaUrl: url,
          expiresAt: expiresAt,
        );
        await widget.onDataChanged();
        if (mounted) _showMessage(context, 'Cerita berhasil diposting.');
      } on Exception catch (error) {
        if (mounted) _showMessage(context, 'Cerita gagal diposting: $error');
      }
    } else if (result == true && mounted) {
      _showMessage(context, 'Judul dan gambar cerita wajib diisi.');
    }
    title.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spot = widget.spot;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: LenisScroll(
        child: CustomScrollView(
          primary: true,
          slivers: [
            SliverAppBar(
              expandedHeight: 320,
              pinned: true,
              foregroundColor: Colors.white,
              backgroundColor: _forest,
              actions: [
                if ((widget.spot.creatorId ==
                            Supabase.instance.client.auth.currentUser?.id ||
                        widget.role == AppRole.admin ||
                        widget.role == AppRole.kurator) &&
                    !widget.isGuest)
                  IconButton(
                    tooltip: 'Edit spot',
                    onPressed: _editSpot,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                IconButton(
                  tooltip: 'Laporkan spot',
                  onPressed: _reportSpot,
                  icon: const Icon(Icons.flag_outlined),
                ),
                IconButton(
                  tooltip: 'Bagikan',
                  onPressed: widget.isGuest
                      ? widget.onRequestRegistration
                      : () => _shareSpot(
                          context,
                          widget.spot,
                          repository: widget.repository,
                        ),
                  icon: const Icon(Icons.share_outlined),
                ),
                IconButton(
                  tooltip: _isSaved ? 'Hapus dari koleksi' : 'Simpan',
                  onPressed: _saveSpot,
                  icon: Icon(_isSaved ? Icons.bookmark : Icons.bookmark_border),
                ),
              ],
              flexibleSpace: LayoutBuilder(
                builder: (context, constraints) {
                  final topInset = MediaQuery.paddingOf(context).top;
                  final minExtent = kToolbarHeight + topInset;
                  final maxExtent = 320 + topInset;
                  final collapseProgress =
                      ((maxExtent - constraints.maxHeight) /
                              (maxExtent - minExtent))
                          .clamp(0.0, 1.0);
                  final titleStart = 12 + (72 - 12) * collapseProgress;
                  return FlexibleSpaceBar(
                    expandedTitleScale: 1,
                    titlePadding: EdgeInsetsDirectional.fromSTEB(
                      titleStart,
                      0,
                      144,
                      16,
                    ),
                    title: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.58),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(
                        spot.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          shadows: [
                            Shadow(color: Colors.black54, blurRadius: 8),
                          ],
                        ),
                      ),
                    ),
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        _NetworkPhoto(image: spot.image),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Color(0x33000000),
                                Color(0xCC000000),
                              ],
                              begin: Alignment.center,
                              end: Alignment.bottomCenter,
                              stops: [0, 0.48, 1],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 18,
                          right: 18,
                          bottom: 72,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _tag(
                                spot.category,
                                const Color(0xFFF7E4C8),
                                _forest,
                              ),
                              const SizedBox(height: 9),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      spot.area,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black54,
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 112),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _InfoGrid(spot: spot),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: () => _openGoogleMaps(context, spot),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Buka lokasi di Google Maps'),
                  ),
                  const SizedBox(height: 8),
                  if (!widget.isGuest || widget.role != AppRole.penjelajah)
                    Row(
                      children: [
                        if (widget.role != AppRole.penjelajah) ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _addToCollection,
                              icon: const Icon(Icons.playlist_add, size: 18),
                              label: const Text('Koleksi'),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        if (!widget.isGuest)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _createStory,
                              icon: const Icon(
                                Icons.auto_stories_outlined,
                                size: 18,
                              ),
                              label: const Text('Buat cerita'),
                            ),
                          ),
                      ],
                    ),
                  const SizedBox(height: 24),
                  _SectionHeading(
                    icon: Icons.auto_stories,
                    title: 'Tentang ${spot.name}',
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      border: Border.all(color: scheme.outlineVariant),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(
                      spot.description.isEmpty
                          ? 'Belum ada ringkasan untuk spot ini.'
                          : spot.description,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        height: 1.65,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  const _SectionHeading(
                    icon: Icons.tips_and_updates_outlined,
                    title: 'Etika & Tips Berkunjung',
                  ),
                  const SizedBox(height: 10),
                  const _TipRow(
                    icon: Icons.hiking,
                    title: 'Gunakan alas kaki anti-selip',
                    detail: 'Bebatuan di dekat air terjun dapat licin.',
                  ),
                  const _TipRow(
                    icon: Icons.volunteer_activism,
                    title: 'Hormati norma adat setempat',
                    detail: 'Berbusana sopan dan ramah kepada warga lokal.',
                  ),
                  const _TipRow(
                    icon: Icons.delete_sweep_outlined,
                    title: 'Bawa pulang sampah',
                    detail: 'Jaga kebersihan kawasan geopark.',
                  ),
                  const SizedBox(height: 20),
                  const _SectionHeading(
                    icon: Icons.star_outline_rounded,
                    title: 'Rating pengunjung',
                  ),
                  const SizedBox(height: 10),
                  FutureBuilder<SpotRatingSummary>(
                    future: _rating,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Text(
                          'Rating gagal dimuat: ${snapshot.error}',
                          style: const TextStyle(color: Color(0xFFB42318)),
                        );
                      }
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const LinearProgressIndicator();
                      }
                      return _SpotRatingCard(
                        summary: snapshot.data ??
                            const SpotRatingSummary(
                              average: 0,
                              count: 0,
                              myRating: null,
                            ),
                        isSaving: _savingRating,
                        onRate: _rateSpot,
                      );
                    },
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      const Expanded(
                        child: _SectionHeading(
                          icon: Icons.chat_bubble_outline,
                          title: 'Komentar & Tips',
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _writeTip,
                        icon: const Icon(Icons.edit_note, size: 18),
                        label: const Text('Tulis Tips'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FutureBuilder<List<ExplorerTip>>(
                    future: _tips,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Text(
                          'Tips gagal dimuat: ${snapshot.error}',
                          style: const TextStyle(color: Color(0xFFB42318)),
                        );
                      }
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final tips = snapshot.data ?? [];
                      if (tips.isEmpty) {
                        return const Text(
                          'Belum ada tips warga. Bagikan pengalaman pertama Anda.',
                          style: TextStyle(color: _muted, fontSize: 12),
                        );
                      }
                      return Column(
                        children: tips
                            .map(
                              (tip) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _ReviewCard(
                                  tip: tip,
                                  onHelpful: () async {
                                    if (widget.isGuest) {
                                      widget.onRequestRegistration();
                                      return;
                                    }
                                    try {
                                      await widget.repository.toggleTipVote(
                                        tip.id,
                                      );
                                      if (mounted) {
                                        setState(() {
                                          _tips = widget.repository.getTips(
                                            widget.spot.id,
                                          );
                                        });
                                      }
                                    } on Exception catch (error) {
                                      if (context.mounted) {
                                        _showMessage(
                                          context,
                                          'Vote gagal disimpan: $error',
                                        );
                                      }
                                    }
                                  },
                                ),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                ]),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outlineVariant)),
          ),
          child: Row(
            children: [
              Icon(
                _isSaved ? Icons.bookmark : Icons.bookmark_border,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _saveSpot,
                  icon: Icon(
                    _isSaved ? Icons.bookmark_remove : Icons.bookmark_add,
                  ),
                  label: Text(_isSaved ? 'Tersimpan' : 'Simpan Spot'),
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.spot});

  final Spot spot;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = [
      _InfoItem(
        icon: Icons.category_outlined,
        title: 'KATEGORI',
        value: spot.category,
      ),
      _InfoItem(
        icon: Icons.location_on_outlined,
        title: 'WILAYAH',
        value: spot.area,
      ),
      _InfoItem(
        icon: Icons.near_me,
        title: 'LATITUDE',
        value: spot.latitude?.toStringAsFixed(5) ?? 'Belum tersedia',
      ),
      _InfoItem(
        icon: Icons.explore_outlined,
        title: 'LONGITUDE',
        value: spot.longitude?.toStringAsFixed(5) ?? 'Belum tersedia',
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        mainAxisExtent: 68,
        children: items,
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  const _InfoItem({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: scheme.secondaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 18, color: scheme.primary),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 11,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(icon, size: 19, color: scheme.primary),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionCard(
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          children: [
            Icon(icon, color: scheme.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                    ),
                  ),
                  Text(
                    detail,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpotRatingCard extends StatelessWidget {
  const _SpotRatingCard({
    required this.summary,
    required this.isSaving,
    required this.onRate,
  });

  final SpotRatingSummary summary;
  final bool isSaving;
  final ValueChanged<int> onRate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.star_rounded, color: scheme.secondary, size: 22),
              const SizedBox(width: 7),
              Text(
                summary.count == 0
                    ? 'Belum ada rating'
                    : '${summary.average.toStringAsFixed(1)} / 5',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (summary.count > 0) ...[
                const SizedBox(width: 5),
                Text(
                  '· ${summary.count} rating',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var value = 1; value <= 5; value++)
                IconButton(
                  tooltip: 'Beri $value bintang',
                  visualDensity: VisualDensity.compact,
                  onPressed: isSaving ? null : () => onRate(value),
                  icon: Icon(
                    value <= (summary.myRating ?? 0)
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: scheme.secondary,
                    size: 30,
                  ),
                ),
            ],
          ),
          Center(
            child: Text(
              summary.myRating == null
                  ? 'Tekan bintang untuk memberi rating'
                  : 'Rating Anda: ${summary.myRating} bintang · tekan untuk mengubah',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.tip, required this.onHelpful});

  final ExplorerTip tip;
  final Future<void> Function() onHelpful;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MotionCard(
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: scheme.secondaryContainer,
                  child: Icon(Icons.person, color: scheme.primary, size: 19),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tip.authorName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        tip.createdAt.toLocal().toString().split(' ').first,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              tip.content,
              style: const TextStyle(fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 24,
                    minHeight: 24,
                  ),
                  onPressed: () async => onHelpful(),
                  icon: const Icon(
                    Icons.thumb_up_outlined,
                    color: _muted,
                    size: 15,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'Membantu (${tip.voteCount})',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(width: 15),
                Icon(Icons.reply, color: scheme.onSurfaceVariant, size: 15),
                const SizedBox(width: 5),
                Text(
                  'Tanggapi',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardCard extends StatelessWidget {
  const _BoardCard({
    required this.collection,
    required this.onTap,
    this.isOwner = false,
    this.onEdit,
    this.onDelete,
    this.onShare,
    super.key,
  });

  final TravelCollection collection;
  final VoidCallback onTap;
  final bool isOwner;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final edit = onEdit;
    final delete = onDelete;
    final share = onShare;
    final actions = <SwipeAction>[
      if (isOwner && edit != null)
        SwipeAction(
          icon: Icons.edit_rounded,
          label: 'Edit',
          backgroundColor: colors.secondaryContainer,
          foregroundColor: colors.onSecondaryContainer,
          onPressed: edit,
        ),
      if (isOwner && delete != null)
        SwipeAction(
          icon: Icons.delete_outline_rounded,
          label: 'Hapus',
          backgroundColor: const Color(0xFFC62828),
          foregroundColor: Colors.white,
          onPressed: delete,
        ),
      if (!isOwner)
        SwipeAction(
          icon: Icons.open_in_new_rounded,
          label: 'Buka',
          backgroundColor: colors.primaryContainer,
          foregroundColor: colors.onPrimaryContainer,
          onPressed: onTap,
        ),
      if (!isOwner && share != null)
        SwipeAction(
          icon: Icons.share_outlined,
          label: 'Bagikan',
          backgroundColor: colors.secondaryContainer,
          foregroundColor: colors.onSecondaryContainer,
          onPressed: share,
        ),
    ];

    return MotionCard(
      child: SwipeActionsCard(
        actions: actions,
        onCardTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(9),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 58,
                height: 58,
                child: _NetworkPhoto(image: collection.coverImage),
              ),
            ),
            title: Text(
              collection.title,
              style: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${collection.description.isEmpty ? 'Koleksi perjalanan' : collection.description}\n'
                '${collection.spotCount} spot · '
                '${collection.duration.isEmpty ? '' : '${collection.duration} · '}${collection.isPublic ? 'Publik' : 'Pribadi'}',
                style: TextStyle(
                  color: colors.onSurfaceVariant,
                  fontSize: 10,
                  height: 1.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            trailing: Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
            isThreeLine: true,
          ),
        ),
      ),
    );
  }
}

class CollectionDetailPage extends StatelessWidget {
  const CollectionDetailPage({
    required this.collection,
    required this.entries,
    required this.onOpenSpot,
    super.key,
  });

  final TravelCollection collection;
  final Future<List<CollectionEntry>> entries;
  final ValueChanged<Spot> onOpenSpot;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(collection.title)),
      body: FutureBuilder<List<CollectionEntry>>(
        future: entries,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Isi koleksi gagal dimuat: ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return Center(
              child: Text(
                'Belum ada spot di dalam koleksi ini.',
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = items[index];
              return Card(
                color: colors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colors.outlineVariant),
                ),
                child: ListTile(
                  onTap: () => onOpenSpot(item.spot),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 54,
                      height: 54,
                      child: _NetworkPhoto(image: item.spot.image),
                    ),
                  ),
                  title: Text(
                    item.spot.name,
                    style: TextStyle(
                      color: colors.onSurface,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  subtitle: Text(
                    item.curatorNote.isEmpty
                        ? item.spot.area
                        : '${item.spot.area}\n${item.curatorNote}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  trailing: Text(
                    '${item.position}',
                    style: TextStyle(
                      color: colors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Reveal extends StatefulWidget {
  const _Reveal({required this.child, this.delay = Duration.zero});

  final Widget child;
  final Duration delay;

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _offset = Tween<Offset>(
      begin: const Offset(0, 0.035),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: SlideTransition(position: _offset, child: widget.child),
  );
}

class _AddStoryCard extends StatelessWidget {
  const _AddStoryCard({required this.onTap, required this.wide});

  final VoidCallback onTap;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Tambah cerita',
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: wide ? 120 : 104,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: scheme.outlineVariant.withValues(alpha: 0.65),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.62),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    color: scheme.primary,
                    size: 40,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  'Tambah cerita',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryCard extends StatelessWidget {
  const _StoryCard({
    required this.creatorName,
    required this.creatorAvatar,
    required this.createdAt,
    required this.image,
    required this.isNew,
    required this.wide,
    required this.onTap,
  });

  final String creatorName;
  final String creatorAvatar;
  final DateTime createdAt;
  final String image;
  final bool isNew;
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: 'Cerita dari $creatorName, ${_compactTimeAgo(createdAt)}',
      child: Material(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: wide ? 120 : 104,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (image.isNotEmpty)
                  Image.network(
                    image,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const Center(
                      child: Icon(Icons.image_not_supported_outlined),
                    ),
                  )
                else
                  const Center(child: Icon(Icons.auto_stories_rounded)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xD9000000)],
                      stops: [0.38, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 8,
                  right: 7,
                  bottom: 10,
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isNew ? scheme.primary : Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: ClipOval(
                          child: creatorAvatar.isEmpty
                              ? Container(
                                  color: scheme.surfaceContainerHighest,
                                  child: Icon(
                                    Icons.person_rounded,
                                    size: 21,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                )
                              : Image.network(
                                  creatorAvatar,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Icon(
                                        Icons.person_rounded,
                                        size: 21,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              creatorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _compactTimeAgo(createdAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: const _LogoImage(size: 48),
    );
  }
}

class _LogoImage extends StatelessWidget {
  const _LogoImage({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(size * 0.28),
    child: SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/luak_explorer_icon.jpg',
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    ),
  );
}

class _NetworkPhoto extends StatelessWidget {
  const _NetworkPhoto({required this.image});

  final String image;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (image.isEmpty) {
      return ColoredBox(
        color: scheme.surfaceContainerLow,
        child: const Center(child: _LogoImage(size: 42)),
      );
    }
    return Image.network(
      image,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Container(
        color: scheme.surfaceContainerLow,
        alignment: Alignment.center,
        child: const _LogoImage(size: 42),
      ),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: scheme.surfaceContainerLow,
          alignment: Alignment.center,
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: scheme.primary,
            ),
          ),
        );
      },
    );
  }
}

Widget _tag(String label, Color background, Color foreground) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: foreground,
        fontSize: 9,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.2,
      ),
    ),
  );
}

String _timeAgo(DateTime dateTime) {
  final difference = DateTime.now().difference(dateTime);
  if (difference.isNegative || difference.inMinutes < 1) return 'baru saja';
  if (difference.inMinutes < 60) return '${difference.inMinutes} menit lalu';
  if (difference.inHours < 24) return '${difference.inHours} jam lalu';
  if (difference.inDays < 30) return '${difference.inDays} hari lalu';
  return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
}

String _compactTimeAgo(DateTime dateTime) {
  final difference = DateTime.now().difference(dateTime);
  if (difference.isNegative || difference.inMinutes < 1) return 'Baru saja';
  if (difference.inMinutes < 60) return '${difference.inMinutes} mnt lalu';
  if (difference.inHours < 24) return '${difference.inHours} jam lalu';
  if (difference.inDays < 30) return '${difference.inDays} hari lalu';
  return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
}

Future<void> _showGuestActionPrompt(
  BuildContext context,
  String message,
  ValueChanged<bool> onRequestRegistration,
) {
  final scheme = Theme.of(context).colorScheme;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      onRequestRegistration(false);
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      foregroundColor: scheme.primary,
                      side: BorderSide(color: scheme.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Masuk'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      onRequestRegistration(true);
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text('Daftar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showTipsSheet(
  BuildContext context,
  ExplorerRepository repository,
  Spot spot, {
  Future<void> Function()? onSubmitted,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _TipsSheet(
      repository: repository,
      spot: spot,
      onSubmitted: onSubmitted,
    ),
  );
}

class _TipsSheet extends StatefulWidget {
  const _TipsSheet({
    required this.repository,
    required this.spot,
    this.onSubmitted,
  });

  final ExplorerRepository repository;
  final Spot spot;
  final Future<void> Function()? onSubmitted;

  @override
  State<_TipsSheet> createState() => _TipsSheetState();
}

class _TipsSheetState extends State<_TipsSheet> {
  late Future<List<ExplorerTip>> _tips;
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _tips = widget.repository.getTips(widget.spot.id);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final content = _controller.text.trim();
    if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.repository.addTip(
        spotId: widget.spot.id,
        content: content,
      );
      _controller.clear();
      setState(() {
        _sending = false;
        _tips = widget.repository.getTips(widget.spot.id);
      });
      await widget.onSubmitted?.call();
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _sending = false);
        _showMessage(context, 'Komentar gagal dikirim: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return AnimatedPadding(
      duration: const Duration(milliseconds: 220),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: DraggableScrollableSheet(
        initialChildSize: 0.62,
        minChildSize: 0.42,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
          child: Column(
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.chat_bubble_outline, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Komentar & tips',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    widget.spot.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: FutureBuilder<List<ExplorerTip>>(
                  future: _tips,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final tips = snapshot.data ?? [];
                    if (tips.isEmpty) {
                      return Center(
                        child: Text(
                          'Belum ada komentar.\nJadilah yang pertama berbagi tips.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      );
                    }
                    return ListView.separated(
                      controller: scrollController,
                      itemCount: tips.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 9),
                      itemBuilder: (context, index) => _ReviewCard(
                        tip: tips[index],
                        onHelpful: () async {
                          await widget.repository.toggleTipVote(tips[index].id);
                          if (mounted) {
                            setState(() {
                              _tips = widget.repository.getTips(widget.spot.id);
                            });
                          }
                        },
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: 'Tulis komentar atau tips...',
                        filled: true,
                        fillColor: scheme.surfaceContainerLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    style: IconButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                    ),
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
