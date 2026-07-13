import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class VideoBackground extends StatefulWidget {
  final String videoUrl;
  final String fallbackImageUrl;

  const VideoBackground({
    super.key,
    required this.videoUrl,
    required this.fallbackImageUrl,
  });

  @override
  State<VideoBackground> createState() => _VideoBackgroundState();
}

class _VideoBackgroundState extends State<VideoBackground> {
  late VideoPlayerController _controller;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    // Initialize the video controller with the network URL
    _controller = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
      ..initialize().then((_) {
        if (mounted) {
          setState(() {
            _isInitialized = true;
          });
          _controller.setVolume(0.0); // Muted for background play
          _controller.setLooping(true); // Loop indefinitely
          _controller.play(); // Auto-start playback
        }
      }).catchError((error) {
        debugPrint("Video background initialization failed: $error");
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Fallback Image Layer (visible instantly while video loads)
        Image.network(
          widget.fallbackImageUrl,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          errorBuilder: (context, error, stackTrace) {
            return Container(color: Colors.black);
          },
        ),
        
        // 2. Video Player Layer (fades in smoothly upon initialization)
        AnimatedOpacity(
          opacity: _isInitialized ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 1000),
          child: _isInitialized
              ? FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: _controller.value.size.width,
                    height: _controller.value.size.height,
                    child: VideoPlayer(_controller),
                  ),
                )
              : const SizedBox.shrink(),
        ),

        // 3. Subtle dark overlay to guarantee text readability
        Container(
          color: Colors.black.withOpacity(0.35),
        ),

        // 4. Backdrop blur overlay
        Positioned.fill(
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 3.0, sigmaY: 3.0),
            child: Container(color: Colors.transparent),
          ),
        ),
      ],
    );
  }
}
