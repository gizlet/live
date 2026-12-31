import 'dart:convert';

enum ChannelKind {
  tv,
  radio;

  static ChannelKind parse(String? value) =>
      value == 'radio' ? ChannelKind.radio : ChannelKind.tv;
}

class Channel {
  const Channel({
    required this.id,
    required this.name,
    required this.url,
    required this.kind,
    this.tagline = '',
    this.badge,
    this.color = 0xFF4F7CFF,
    this.custom = false,
  });

  final String id;
  final String name;
  final String url;
  final ChannelKind kind;
  final String tagline;
  final String? badge;
  final int color;
  final bool custom;

  Channel withKind(ChannelKind kind) => Channel(
    id: id,
    name: name,
    url: url,
    kind: kind,
    tagline: tagline,
    badge: badge,
    color: color,
    custom: custom,
  );

  String get subtitle {
    if (tagline.isNotEmpty) return tagline;
    final host = Uri.tryParse(url)?.host;
    return host == null || host.isEmpty ? url : host;
  }

  String get badgeText {
    final explicit = badge;
    if (explicit != null && explicit.isNotEmpty) return explicit;
    final words = name.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) return '?';
    final first = words.first;
    if (RegExp(r'^[\x00-\x7F]+$').hasMatch(first)) {
      if (words.length > 1) {
        return words
            .take(2)
            .map((word) => String.fromCharCode(word.runes.first))
            .join()
            .toUpperCase();
      }
      return first.length <= 4
          ? first.toUpperCase()
          : first.substring(0, 2).toUpperCase();
    }
    return String.fromCharCodes(first.runes.take(2));
  }

  static int _lastIdMicros = 0;

  factory Channel.custom({
    required String name,
    required String url,
    required ChannelKind kind,
    String tagline = '',
  }) {
    final now = DateTime.now().microsecondsSinceEpoch;
    final micros = now > _lastIdMicros ? now : _lastIdMicros + 1;
    _lastIdMicros = micros;
    final stamp = micros.toRadixString(36);
    return Channel(
      id: 'user-$stamp',
      name: name,
      url: url,
      kind: kind,
      tagline: tagline,
      color: colorFor(name),
      custom: true,
    );
  }

  factory Channel.fromJson(Map<String, dynamic> json) {
    final name = json['name'] as String? ?? '';
    return Channel(
      id: json['id'] as String? ?? 'user-${name.hashCode}',
      name: name,
      url: json['url'] as String? ?? '',
      kind: ChannelKind.parse(json['kind'] as String?),
      tagline: json['tagline'] as String? ?? '',
      color: colorFor(name),
      custom: true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'url': url,
    'kind': kind.name,
    if (tagline.isNotEmpty) 'tagline': tagline,
  };

  static const palette = [
    0xFF4F7CFF,
    0xFFFF6B6B,
    0xFF2EC4B6,
    0xFFFFB648,
    0xFFB46BFF,
    0xFF3DDC97,
    0xFFFF7EB6,
    0xFF4CC9F0,
  ];

  static int colorFor(String name) {
    var hash = 0;
    for (final unit in utf8.encode(name)) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    return palette[hash % palette.length];
  }
}

bool isStreamUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null || uri.host.isEmpty) return false;
  return uri.scheme == 'http' || uri.scheme == 'https';
}

const _audioExtensions = [
  '.mp3',
  '.aac',
  '.oga',
  '.opus',
  '.flac',
  '.m4a',
  '.wav',
];

bool isAudioStreamUrl(String value) {
  final path = Uri.tryParse(value.trim())?.path.toLowerCase();
  if (path == null || path.isEmpty) return false;
  return _audioExtensions.any(path.endsWith);
}

final _radioTruePattern = RegExp(
  r'''(?:^|[\s,])radio\s*=\s*(?:"(?:true|1|yes)"|'(?:true|1|yes)'|(?:true|1|yes)(?=$|[\s,]))''',
  caseSensitive: false,
);
final _radioFalsePattern = RegExp(
  r'''(?:^|[\s,])radio\s*=\s*(?:"(?:false|0|no)"|'(?:false|0|no)'|(?:false|0|no)(?=$|[\s,]))''',
  caseSensitive: false,
);
final _groupTitlePattern = RegExp(
  r'''group-title\s*=\s*(?:"([^"]*)"|'([^']*)')''',
  caseSensitive: false,
);
final _tvWordPattern = RegExp(r'\btv\b', caseSensitive: false);
final _radioWordPattern = RegExp(r'radio', caseSensitive: false);

int _extinfSeparator(String line) {
  int? quote;
  for (var i = 0; i < line.length; i++) {
    final code = line.codeUnitAt(i);
    if (quote != null) {
      if (code == quote) quote = null;
    } else if (code == 0x22) {
      quote = code;
    } else if (code == 0x27 &&
        (i == 0 ||
            line.codeUnitAt(i - 1) == 0x3D ||
            line.codeUnitAt(i - 1) <= 0x20)) {
      quote = code;
    } else if (code == 0x2C) {
      return i;
    }
  }
  return line.lastIndexOf(',');
}

bool _isRadioGroup(String group) {
  if (group.isEmpty) return false;
  if (group.contains('电台') ||
      group.contains('電台') ||
      group.contains('收音机') ||
      group.contains('收音機')) {
    return true;
  }
  if (group.contains('电视') ||
      group.contains('電視') ||
      _tvWordPattern.hasMatch(group)) {
    return false;
  }
  return _radioWordPattern.hasMatch(group) ||
      group.contains('广播') ||
      group.contains('廣播');
}

ChannelKind? _kindFromHeader(String header) {
  if (_radioTruePattern.hasMatch(header)) return ChannelKind.radio;
  if (_radioFalsePattern.hasMatch(header)) return ChannelKind.tv;
  final match = _groupTitlePattern.firstMatch(header);
  final group = match?.group(1) ?? match?.group(2) ?? '';
  return _isRadioGroup(group) ? ChannelKind.radio : null;
}

List<Channel> parseM3u(String source, {ChannelKind fallback = ChannelKind.tv}) {
  final clean = source.startsWith('\uFEFF') ? source.substring(1) : source;
  final channels = <Channel>[];
  String? pendingName;
  ChannelKind? pendingKind;
  var index = 0;
  for (final raw in const LineSplitter().convert(clean)) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      final comma = _extinfSeparator(line);
      pendingName = comma >= 0 ? line.substring(comma + 1).trim() : null;
      final header = comma >= 0 ? line.substring(0, comma) : line;
      pendingKind = _kindFromHeader(header);
      continue;
    }
    if (line.length >= 8 && line.substring(0, 8).toUpperCase() == '#EXTGRP:') {
      if (pendingKind == null && _isRadioGroup(line.substring(8).trim())) {
        pendingKind = ChannelKind.radio;
      }
      continue;
    }
    if (line.startsWith('#')) continue;
    if (!isStreamUrl(line)) {
      pendingName = null;
      pendingKind = null;
      continue;
    }
    final name = (pendingName == null || pendingName.isEmpty)
        ? Uri.parse(line).host
        : pendingName;
    final kind =
        pendingKind ?? (isAudioStreamUrl(line) ? ChannelKind.radio : fallback);
    final channel = Channel.custom(name: name, url: line, kind: kind);
    channels.add(
      Channel(
        id: '${channel.id}-${index++}',
        name: channel.name,
        url: channel.url,
        kind: channel.kind,
        color: channel.color,
        custom: true,
      ),
    );
    pendingName = null;
    pendingKind = null;
  }
  return channels;
}
