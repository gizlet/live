import '../channel.dart';
import '../library.dart';
import 'lan_import_io.dart'
    if (dart.library.js_interop) 'lan_import_web.dart'
    as backend;

/// One local IPv4 address advertised by the temporary LAN import server.
class LanAddress {
  const LanAddress({required this.interfaceName, required this.address});

  final String interfaceName;
  final String address;

  @override
  bool operator ==(Object other) =>
      other is LanAddress &&
      other.interfaceName == interfaceName &&
      other.address == address;

  @override
  int get hashCode => Object.hash(interfaceName, address);

  @override
  String toString() => '$interfaceName ($address)';
}

/// Event emitted to the handheld UI whenever the phone imports channels.
sealed class LanImportEvent {
  const LanImportEvent();
}

final class LanChannelAdded extends LanImportEvent {
  const LanChannelAdded(this.channel);

  final Channel channel;
}

final class LanPlaylistImported extends LanImportEvent {
  const LanPlaylistImported(this.summary);

  final ImportSummary summary;
}

/// A running temporary LAN HTTP server for phone QR-code import.
abstract class LanImportSession {
  int get port;
  String get token;
  List<LanAddress> get addresses;
  Stream<LanImportEvent> get events;

  /// Full URL a phone can scan or open for [address].
  String urlFor(LanAddress address) =>
      'http://${address.address}:$port/s/$token';

  /// Stops the HTTP server immediately and releases its socket.
  Future<void> close();
}

typedef LanImportStarter = Future<LanImportSession> Function(
  ChannelLibrary library, {
  bool zh,
});

abstract final class LanImportServer {
  /// Whether this platform can host a local LAN HTTP server (`false` on Web).
  static bool get isSupported => backend.isLanImportSupported;

  /// Starts a temporary LAN import HTTP server bound to an ephemeral port.
  static Future<LanImportSession> start(
    ChannelLibrary library, {
    bool zh = false,
  }) => backend.startLanImportServer(library, zh: zh);
}

const _excludedInterfacePrefixes = [
  'lo',
  'tun',
  'tap',
  'veth',
  'docker',
  'virbr',
  'br-',
  'dummy',
  'wg',
  'tailscale',
  'zt',
  'utun',
  'awdl',
  'llw',
  'anpi',
  'gif',
  'stf',
  'bridge',
  'ap',
  'ppp',
  'wwan',
  'p2p',
];

bool _isExcludedInterface(String name) {
  final lower = name.toLowerCase();
  if (lower.isEmpty) return true;
  for (final prefix in _excludedInterfacePrefixes) {
    if (lower == prefix || lower.startsWith(prefix)) return true;
  }
  return false;
}

List<int>? _parseIpv4(String address) {
  final parts = address.split('.');
  if (parts.length != 4) return null;
  final octets = <int>[];
  for (final part in parts) {
    final value = int.tryParse(part);
    if (value == null || value < 0 || value > 255) return null;
    octets.add(value);
  }
  return octets;
}

bool _isUsableIpv4(List<int> o) {
  final a = o[0];
  final b = o[1];
  if (a == 0 || a == 127) return false;
  if (a == 169 && b == 254) return false; // Link-local AutoIP (e.g. usb0)
  if (a >= 224) return false; // Multicast / reserved / broadcast
  return true;
}

bool _isPrivateRfc1918(List<int> o) {
  final a = o[0];
  final b = o[1];
  return a == 192 && b == 168 || a == 10 || (a == 172 && b >= 16 && b <= 31);
}

bool _isCgnat(List<int> o) => o[0] == 100 && o[1] >= 64 && o[1] <= 127;

bool _isWifiInterface(String name) {
  final lower = name.toLowerCase();
  return lower.startsWith('wlan') ||
      lower.startsWith('wlx') ||
      lower.startsWith('wlp') ||
      lower.startsWith('wlo') ||
      lower.startsWith('mlan') ||
      lower == 'en0';
}

bool _isEthernetInterface(String name) {
  final lower = name.toLowerCase();
  return lower.startsWith('eth') ||
      lower.startsWith('enx') ||
      lower.startsWith('enp') ||
      lower.startsWith('eno') ||
      (lower.startsWith('en') && lower != 'en0');
}

bool _isUsbGadgetInterface(String name) => name.toLowerCase().startsWith('usb');

int _addressPriority(LanAddress candidate, List<int> octets) {
  final private = _isPrivateRfc1918(octets);
  final name = candidate.interfaceName;
  if (private) {
    if (_isWifiInterface(name)) return 0;
    if (_isEthernetInterface(name)) return 1;
    if (!_isUsbGadgetInterface(name)) return 2;
    return 3;
  }
  if (!_isCgnat(octets) &&
      (_isWifiInterface(name) || _isEthernetInterface(name))) {
    return 4;
  }
  return 5;
}

/// Filters and ranks reachable local IPv4 addresses for phone LAN access.
///
/// Mirrors Gizlet OS interface rules: excludes loopback, link-local
/// `169.254.0.0/16` (such as direct-cable `usb0`), and virtual/tunnel
/// interfaces (such as `tun-usb0`, `tailscale0`, `docker0`, `utun*`), then
/// prefers Wi-Fi over wired Ethernet and RFC1918 LAN addresses over CGNAT.
List<LanAddress> selectLanAddresses(Iterable<LanAddress> raw) {
  final scored = <(LanAddress, int)>[];
  for (final item in raw) {
    if (_isExcludedInterface(item.interfaceName)) continue;
    final octets = _parseIpv4(item.address);
    if (octets == null || !_isUsableIpv4(octets)) continue;
    scored.add((item, _addressPriority(item, octets)));
  }
  scored.sort((a, b) {
    final byRank = a.$2.compareTo(b.$2);
    if (byRank != 0) return byRank;
    final byName = a.$1.interfaceName.compareTo(b.$1.interfaceName);
    if (byName != 0) return byName;
    return a.$1.address.compareTo(b.$1.address);
  });
  final seenAddresses = <String>{};
  return [
    for (final (candidate, _) in scored)
      if (seenAddresses.add(candidate.address)) candidate,
  ];
}
