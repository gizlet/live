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

  factory Channel.custom({
    required String name,
    required String url,
    required ChannelKind kind,
    String tagline = '',
  }) {
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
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

List<Channel> parseM3u(String source, {ChannelKind fallback = ChannelKind.tv}) {
  final channels = <Channel>[];
  String? pendingName;
  ChannelKind? pendingKind;
  var index = 0;
  for (final raw in const LineSplitter().convert(source)) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      final comma = line.lastIndexOf(',');
      pendingName = comma >= 0 ? line.substring(comma + 1).trim() : null;
      final header = comma >= 0 ? line.substring(0, comma) : line;
      final radio =
          RegExp(r'radio="?true"?', caseSensitive: false).hasMatch(header) ||
          RegExp(
            r'group-title="[^"]*radio',
            caseSensitive: false,
          ).hasMatch(header);
      pendingKind = radio ? ChannelKind.radio : null;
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
    final channel = Channel.custom(
      name: name,
      url: line,
      kind: pendingKind ?? fallback,
    );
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
