import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/device_security_service.dart';

/// Full-screen swipeable pinch-to-zoom gallery for profile photos and captions.
class VynkPhotoGalleryScreen extends StatefulWidget {
  final List<String> urls;
  final List<String> captions;
  final int initialIndex;
  final String title;
  final bool protectScreen;

  const VynkPhotoGalleryScreen({
    super.key,
    required this.urls,
    this.captions = const [],
    this.initialIndex = 0,
    required this.title,
    this.protectScreen = true,
  });

  static Future<void> open(
    BuildContext context, {
    required List<String> urls,
    List<String> captions = const [],
    int initialIndex = 0,
    required String title,
    bool protectScreen = true,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        pageBuilder: (_, _, _) => VynkPhotoGalleryScreen(
          urls: urls,
          captions: captions,
          initialIndex: initialIndex,
          title: title,
          protectScreen: protectScreen,
        ),
      ),
    );
  }

  @override
  State<VynkPhotoGalleryScreen> createState() => _VynkPhotoGalleryScreenState();
}

class _VynkPhotoGalleryScreenState extends State<VynkPhotoGalleryScreen> {
  late final PageController _pageController;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(
      0,
      widget.urls.isEmpty ? 0 : widget.urls.length - 1,
    );
    _pageController = PageController(initialPage: _index);
    if (widget.protectScreen) {
      DeviceSecurityService.instance.pushEphemeralSecure();
    }
  }

  @override
  void dispose() {
    if (widget.protectScreen) {
      DeviceSecurityService.instance.popEphemeralSecure();
    }
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caption = _index < widget.captions.length
        ? widget.captions[_index].trim()
        : '';

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.urls.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => Center(
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 3.5,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CachedNetworkImage(
                        imageUrl: widget.urls[i],
                        fit: BoxFit.contain,
                      ),
                      if (widget.protectScreen)
                        IgnorePointer(
                          child: Transform.rotate(
                            angle: -0.38,
                            child: Text(
                              'VYNK · PRIVATE VIEW',
                              style: GoogleFonts.outfit(
                                color: Colors.white.withValues(alpha: 0.14),
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2.2,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 14,
              right: 14,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (widget.urls.length > 1)
                          Text(
                            '${_index + 1} of ${widget.urls.length}',
                            style: GoogleFonts.outfit(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close gallery',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white12,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            if (caption.isNotEmpty)
              Positioned(
                left: 20,
                right: 20,
                bottom: 24,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Text(
                    caption,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
