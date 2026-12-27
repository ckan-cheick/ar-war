import 'package:ar_war/features/game/services/body_camera.dart';
import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';

/// Image de la caméra en plein écran, recadrée sans déformation.
class CameraView extends StatelessWidget {
  const CameraView({super.key, required this.camera});
  final BodyCamera camera;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: camera.state,
        builder: (context, state, _) {
          final c = camera.controller, size = c?.value.previewSize;
          if (state != CameraState.live || c == null || size == null) return const SizedBox.expand();
          return ClipRect(
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: size.longestSide, height: size.shortestSide, child: CameraPreview(c)),
            ),
          );
        },
      );
}
