import 'dart:io';

import 'package:flutter/material.dart';

/// Kayıtlı görsel; dosya bozuksa açıklama gösterir.
class ScheduleImage extends StatelessWidget {
  const ScheduleImage({super.key, required this.file});

  final File file;

  @override
  Widget build(BuildContext context) => Image.file(
    file,
    fit: BoxFit.contain,
    // Saydam görseller koyu temada da beyaz zeminde okunur
    color: Colors.white,
    colorBlendMode: BlendMode.dstOver,
    semanticLabel: 'Program görseli',
    errorBuilder: (_, _, _) => const Center(
      child: Text(
        'Görsel açılamadı. Başka bir görsel seçin.',
        textAlign: TextAlign.center,
      ),
    ),
  );
}

/// Tam ekran görsel: iki parmakla veya çift dokunarak yakınlaştırma.
class ScheduleImageViewer extends StatefulWidget {
  const ScheduleImageViewer({
    super.key,
    required this.title,
    required this.file,
  });

  final String title;
  final File file;

  @override
  State<ScheduleImageViewer> createState() => _ScheduleImageViewerState();
}

class _ScheduleImageViewerState extends State<ScheduleImageViewer> {
  static const _doubleTapScale = 3.0;

  final _transform = TransformationController();
  Offset _tapPosition = Offset.zero;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_transform.value.getMaxScaleOnAxis() > 1.01) {
      _transform.value = Matrix4.identity();
      return;
    }
    // Dokunulan nokta yerinde kalır
    _transform.value = Matrix4.identity()
      ..translateByDouble(
        -_tapPosition.dx * (_doubleTapScale - 1),
        -_tapPosition.dy * (_doubleTapScale - 1),
        0,
        1,
      )
      ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: SafeArea(
      child: GestureDetector(
        onDoubleTapDown: (details) => _tapPosition = details.localPosition,
        onDoubleTap: _toggleZoom,
        child: InteractiveViewer(
          transformationController: _transform,
          maxScale: 8,
          child: SizedBox.expand(child: ScheduleImage(file: widget.file)),
        ),
      ),
    ),
  );
}
