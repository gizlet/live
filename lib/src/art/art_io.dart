import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../channel.dart';
import '../environment.dart';
import 'art.dart';

ChannelArt createChannelArt() {
  final saves = Platform.environment['GIZLET_SAVE_DIR'];
  if (!isGizletDevice() || saves == null || saves.isEmpty) {
    return const NoChannelArt();
  }
  return BadgeArt(Directory('$saves/cache/art'));
}

/// Renders each channel's badge (the logo the app shows for it) to a PNG.
class BadgeArt implements ChannelArt {
  BadgeArt(this.directory, {this.size = 256});

  final Directory directory;
  final int size;
  final _pending = <String, Future<String?>>{};

  @override
  Future<String?> pathFor(Channel channel) {
    // The name is part of the key so a renamed custom channel gets a new file.
    final key = '${channel.id}|${channel.badgeText}|${channel.color}';
    return _pending[key] ??= _render(channel, key);
  }

  Future<String?> _render(Channel channel, String key) async {
    final file = File('${directory.path}/${_fileName(key)}.png');
    try {
      if (await file.exists()) return file.path;
      final png = await renderBadgePng(channel, size);
      if (png == null) {
        _pending.remove(key);
        return null;
      }
      await directory.create(recursive: true);
      final temp = File('${file.path}.tmp');
      await temp.writeAsBytes(png, flush: true);
      await temp.rename(file.path);
      return file.path;
    } on Exception {
      _pending.remove(key);
      return null;
    }
  }

  static String _fileName(String key) {
    var hash = 0xcbf29ce484222325;
    for (final unit in key.codeUnits) {
      hash = ((hash ^ unit) * 0x100000001b3) & 0xffffffffffff;
    }
    return hash.toRadixString(16).padLeft(12, '0');
  }
}

/// The channel badge as drawn by `ChannelBadge`, [size] pixels square.
Future<List<int>?> renderBadgePng(Channel channel, int size) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final extent = size.toDouble();
  final rect = Offset.zero & Size(extent, extent);
  final color = Color(channel.color);
  final rounded = RRect.fromRectAndRadius(rect, Radius.circular(extent * 0.28));

  canvas.drawRRect(
    rounded,
    Paint()
      ..shader = LinearGradient(
        colors: [color, Color.lerp(color, const Color(0xFF000000), 0.35)!],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect),
  );
  canvas.drawRRect(
    rounded.deflate(extent / 72),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = extent / 36
      ..color = const Color(0x24FFFFFF),
  );

  final text = TextPainter(
    text: TextSpan(
      text: channel.badgeText,
      style: const TextStyle(
        color: Color(0xFFFFFFFF),
        fontFamily: 'Inter',
        fontFamilyFallback: ['DroidSansFallback'],
        fontWeight: FontWeight.w800,
        fontSize: 100,
        letterSpacing: -0.3,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();
  final inner = extent * 0.76;
  final scale = [
    inner / text.width,
    inner / text.height,
  ].reduce((a, b) => a < b ? a : b);
  canvas.translate(
    (extent - text.width * scale) / 2,
    (extent - text.height * scale) / 2,
  );
  canvas.scale(scale);
  text.paint(canvas, Offset.zero);
  text.dispose();

  final picture = recorder.endRecording();
  try {
    final image = await picture.toImage(size, size);
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return bytes?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } finally {
    picture.dispose();
  }
}
