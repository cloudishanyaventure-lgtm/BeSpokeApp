import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

import '../api.dart';
import '../models.dart';
import '../screens/designer_profile_screen.dart' show OutlineButtonRow, PhotoBadge;
import '../screens/discover_screens.dart' show netImage;
import '../theme.dart';

/// A film's poster with a play button. Nothing loads or plays until tapped
/// (data plans), and then it opens full screen.
class FilmPoster extends StatelessWidget {
  final Film film;
  final String? fallbackPoster;
  const FilmPoster(this.film, {super.key, this.fallbackPoster});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Play film${film.captionsUrl == null ? '' : ', with captions'}',
    child: GestureDetector(
      onTap: () => openFilm(context, film),
      child: Stack(fit: StackFit.expand, children: [
        netImage(film.posterUrl ?? fallbackPoster),
        const Center(
          child: CircleAvatar(
            radius: 28,
            backgroundColor: Colors.black54,
            child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 36),
          ),
        ),
        Positioned(left: 14, bottom: 14, child: PhotoBadge(film.badge.isEmpty ? 'Film' : 'Film · ${film.badge}', play: true)),
      ]),
    ),
  );
}

void openFilm(BuildContext context, Film film) => Navigator.of(context).push(
  MaterialPageRoute(fullscreenDialog: true, builder: (_) => FilmScreen(film: film)),
);

class FilmScreen extends StatefulWidget {
  final Film film;
  const FilmScreen({super.key, required this.film});

  @override
  State<FilmScreen> createState() => _FilmScreenState();
}

class _FilmScreenState extends State<FilmScreen> {
  late final VideoPlayerController _video = VideoPlayerController.networkUrl(
    Uri.parse(fileUrl(widget.film.videoUrl)),
    closedCaptionFile: widget.film.captionsUrl == null ? null : _captions(widget.film.captionsUrl!),
  );
  late final Future<void> _ready = _start();
  bool _captionsOn = true;

  /// Captions are public files next to the film; a failed fetch just means none.
  static Future<ClosedCaptionFile> _captions(String url) async {
    try {
      final res = await http.get(Uri.parse(fileUrl(url))).timeout(const Duration(seconds: 15));
      return WebVTTCaptionFile(res.statusCode == 200 ? res.body : 'WEBVTT');
    } catch (_) {
      return WebVTTCaptionFile('WEBVTT');
    }
  }

  Future<void> _start() async {
    await _video.initialize();
    await _video.play();
  }

  @override
  void dispose() {
    _video.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      actions: [
        if (widget.film.captionsUrl != null)
          IconButton(
            tooltip: _captionsOn ? 'Hide captions' : 'Show captions',
            icon: Icon(_captionsOn ? Icons.closed_caption_rounded : Icons.closed_caption_off_outlined),
            onPressed: () => setState(() { _captionsOn = !_captionsOn; }),
          ),
      ],
    ),
    body: FutureBuilder<void>(
      future: _ready,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Text("This film couldn't be played.", style: bodyText(14, color: Colors.white70)),
          );
        }
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator(color: Colors.white));
        }
        return GestureDetector(
          onTap: () => setState(() { _video.value.isPlaying ? _video.pause() : _video.play(); }),
          child: Center(
            child: AspectRatio(
              aspectRatio: _video.value.aspectRatio,
              child: Stack(alignment: Alignment.bottomCenter, children: [
                VideoPlayer(_video),
                ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: _video,
                  builder: (context, v, _) => Column(mainAxisSize: MainAxisSize.min, children: [
                    if (_captionsOn) ClosedCaption(text: v.caption.text),
                    if (!v.isPlaying)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 24),
                        child: Icon(Icons.play_circle_outline_rounded, color: Colors.white, size: 56),
                      ),
                    VideoProgressIndicator(_video, allowScrubbing: true, colors: const VideoProgressColors(playedColor: terra)),
                  ]),
                ),
              ]),
            ),
          ),
        );
      },
    ),
  );
}

/// Shows the left [share] of the before photo.
class BeforeClip extends CustomClipper<Rect> {
  final double share;
  const BeforeClip(this.share);

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(BeforeClip old) => old.share != share;
}

/// Before and after of one room. Opens on the after photo; drag the handle
/// (or use the buttons, for screen readers) to reveal the before.
class BeforeAfter extends StatefulWidget {
  final String before;
  final String after;
  final String? room;

  /// Edge to edge at the top of a page: square corners, no side margin.
  final bool fullBleed;
  const BeforeAfter({super.key, required this.before, required this.after, this.room, this.fullBleed = false});

  @override
  State<BeforeAfter> createState() => _BeforeAfterState();
}

class _BeforeAfterState extends State<BeforeAfter> {
  /// Share of the width showing the before photo, from the left.
  double _split = 0;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    AspectRatio(
      aspectRatio: 4 / 3,
      child: LayoutBuilder(
        builder: (context, box) => GestureDetector(
          onHorizontalDragUpdate: (d) =>
              setState(() { _split = (_split + d.delta.dx / box.maxWidth).clamp(0.0, 1.0); }),
          child: ClipRRect(
            borderRadius: widget.fullBleed ? BorderRadius.zero : cardRadius,
            child: Stack(fit: StackFit.expand, children: [
              netImage(widget.after),
              // A clipper, not Align(widthFactor): inside a filled Stack the
              // child is forced to full width and nothing gets clipped.
              ClipRect(clipper: BeforeClip(_split), child: netImage(widget.before)),
              Positioned(
                left: (box.maxWidth * _split - 16).clamp(0.0, box.maxWidth - 32),
                top: 0,
                bottom: 0,
                child: Column(children: [
                  Expanded(child: Container(width: 2, color: Colors.white)),
                  const CircleAvatar(
                    radius: 16,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.compare_arrows_rounded, size: 18, color: ink),
                  ),
                  Expanded(child: Container(width: 2, color: Colors.white)),
                ]),
              ),
              if (_split > 0.15) const Positioned(left: 14, bottom: 14, child: PhotoBadge('BEFORE')),
              if (_split < 0.85) const Positioned(right: 14, bottom: 14, child: PhotoBadge('AFTER')),
            ]),
          ),
        ),
      ),
    ),
    Padding(
      padding: EdgeInsets.fromLTRB(widget.fullBleed ? 20 : 0, 10, widget.fullBleed ? 20 : 0, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.room != null) ...[
          Text(widget.room!, style: bodyText(13.5, color: ink, weight: FontWeight.w600)),
          const SizedBox(height: 8),
        ],
        OutlineButtonRow(
          'Show before',
          _split >= 0.5 ? null : () => setState(() { _split = 1; }),
          'Show after',
          _split < 0.5 ? null : () => setState(() { _split = 0; }),
        ),
      ]),
    ),
  ]);
}
