import '../library.dart';
import 'lan_import.dart';

const bool isLanImportSupported = false;

Future<LanImportSession> startLanImportServer(
  ChannelLibrary library, {
  bool zh = false,
}) => Future.error(
  UnsupportedError('LAN QR import is not available in web previews.'),
);
