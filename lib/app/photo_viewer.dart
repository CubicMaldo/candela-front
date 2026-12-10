import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../auth/widgets.dart' show AlwaysNight;
import '../theme.dart';
import '../models.dart';
import 'report_dialog.dart';
import 'user_profile_sheet.dart';

/// Opens a check-in photo full screen over the night background, with
/// pinch-to-zoom and minimal metadata.
void showPhotoViewer(BuildContext context, CheckInEvent event) {
  if (event.photoUrl == null) return;
  HapticFeedback.selectionClick();
  Navigator.push(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _PhotoViewerScreen(event: event),
    ),
  );
}

class _PhotoViewerScreen extends StatelessWidget {
  final CheckInEvent event;
  const _PhotoViewerScreen({required this.event});

  @override
  Widget build(BuildContext context) =>
      AlwaysNight(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    const n = CandelaPalette.night;
    return Scaffold(
      backgroundColor: n.bg,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: InteractiveViewer(
                maxScale: 4,
                child: Center(
                  child: Hero(
                    tag: 'checkin-photo-${event.checkinId}',
                    child: CachedNetworkImage(
                      imageUrl: event.photoUrl!,
                      fit: BoxFit.contain,
                      errorWidget: (_, _, _) => Icon(
                        Icons.hide_image_outlined,
                        size: 48,
                        color: n.t3,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(spacingScreen),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Material(
                        color: Colors.black.withValues(alpha: 0.4),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => showReportDialog(
                            context,
                            targetType: 'PHOTO',
                            targetId: event.checkinId,
                          ),
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.flag_outlined,
                              color: n.t1,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                      Material(
                        color: Colors.black.withValues(alpha: 0.4),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.pop(context),
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(
                              Icons.close_rounded,
                              color: n.t1,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: () => showUserProfileSheet(
                            context,
                            event.user.username,
                          ),
                          child: Text(
                            '@${event.user.username}',
                            style: candelaType(
                              size: 15,
                              weight: FontWeight.w500,
                              color: n.t1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${event.place.name} · ${timeAgo(event.checkedInAt)}',
                          style: candelaType(
                            size: 13,
                            color: n.t2,
                            tabular: true,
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
