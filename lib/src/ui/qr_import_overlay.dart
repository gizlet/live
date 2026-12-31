import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gizlet_device_input/gizlet_device_input.dart';
import 'package:qr/qr.dart';

import '../lan_import/lan_import.dart';
import '../library.dart';
import 'strings.dart';
import 'theme.dart';

/// Pixel-aligned QR code rendered inside a [RepaintBoundary] without blur or
/// clipping so handheld Mali-G31 frames stay sharp and fast.
class QrCodeView extends StatefulWidget {
  const QrCodeView({
    super.key,
    required this.data,
    this.size = 188,
    this.quietModules = 4,
  });

  final String data;
  final double size;
  final int quietModules;

  @override
  State<QrCodeView> createState() => _QrCodeViewState();
}

class _QrCodeViewState extends State<QrCodeView> {
  late QrImage _image;

  @override
  void initState() {
    super.initState();
    _image = _encode(widget.data);
  }

  @override
  void didUpdateWidget(QrCodeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _image = _encode(widget.data);
    }
  }

  static QrImage _encode(String data) {
    final code = QrCode(
      payload: QrPayload.fromString(data),
      errorCorrectLevel: QrErrorCorrectLevel.medium,
    );
    return QrImage(code);
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: CustomPaint(
          painter: _QrPainter(image: _image, quietModules: widget.quietModules),
        ),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter({required this.image, required this.quietModules});

  final QrImage image;
  final int quietModules;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    final count = image.moduleCount;
    final total = count + quietModules * 2;
    final moduleSize = (size.shortestSide / total).floorToDouble();
    if (moduleSize <= 0) return;

    final gridExtent = count * moduleSize;
    final originX = ((size.width - gridExtent) / 2).floorToDouble();
    final originY = ((size.height - gridExtent) / 2).floorToDouble();
    final dark = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;

    for (var row = 0; row < count; row++) {
      for (var col = 0; col < count; col++) {
        if (!image.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            originX + col * moduleSize,
            originY + row * moduleSize,
            moduleSize,
            moduleSize,
          ),
          dark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.quietModules != quietModules;
}

/// Modal overlay that hosts a temporary LAN HTTP server for the duration of
/// its lifecycle and closes the socket immediately when dismissed or disposed.
class QrImportOverlay extends StatefulWidget {
  const QrImportOverlay({
    super.key,
    required this.library,
    required this.onClose,
    required this.onToast,
    this.starter,
  });

  final ChannelLibrary library;
  final VoidCallback onClose;
  final ValueChanged<String> onToast;
  final LanImportStarter? starter;

  @override
  State<QrImportOverlay> createState() => _QrImportOverlayState();
}

class _QrImportOverlayState extends State<QrImportOverlay> {
  final _scopeNode = FocusScopeNode(debugLabel: 'qr overlay');
  final _switchIpNode = FocusNode(debugLabel: 'qr switch ip');
  final _refreshNode = FocusNode(debugLabel: 'qr refresh');
  final _doneNode = FocusNode(debugLabel: 'qr done');

  LanImportSession? _session;
  StreamSubscription<LanImportEvent>? _eventSub;
  bool _starting = true;
  bool _disposed = false;
  int _generation = 0;
  String? _error;
  int _addressIndex = 0;
  final List<String> _recentEvents = [];
  int _syncedTotal = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_startServer(initial: true));
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    unawaited(_teardownSession());
    _switchIpNode.dispose();
    _refreshNode.dispose();
    _doneNode.dispose();
    _scopeNode.dispose();
    super.dispose();
  }

  Future<void> _teardownSession() async {
    final sub = _eventSub;
    _eventSub = null;
    final session = _session;
    _session = null;
    if (sub != null) unawaited(sub.cancel());
    if (session != null) await session.close();
  }

  Future<void> _startServer({bool initial = false}) async {
    final gen = ++_generation;
    if (!initial && mounted) {
      setState(() {
        _starting = true;
        _error = null;
      });
    }
    await _teardownSession();
    if (_disposed || gen != _generation) return;

    final start = widget.starter ?? LanImportServer.start;
    try {
      final session = await start(widget.library, zh: strings.zh);
      if (_disposed || gen != _generation) {
        await session.close();
        return;
      }
      _session = session;
      _addressIndex = 0;
      _eventSub = session.events.listen(_onImportEvent);
      setState(() => _starting = false);
      _focusDefault();
    } on Object catch (error) {
      if (_disposed || gen != _generation) return;
      setState(() {
        _starting = false;
        _error = error.toString();
      });
      _focusDefault();
    }
  }

  void _onImportEvent(LanImportEvent event) {
    if (!mounted) return;
    final (String message, int count) = switch (event) {
      LanChannelAdded(:final channel) => (strings.added(channel.name), 1),
      LanPlaylistImported(:final summary) => (
        strings.importResult(summary),
        summary.total,
      ),
    };
    setState(() {
      _syncedTotal += count;
      _recentEvents.insert(0, message);
      if (_recentEvents.length > 3) _recentEvents.removeLast();
    });
    widget.onToast(message);
  }

  bool get _hasMultipleAddresses => (_session?.addresses.length ?? 0) > 1;

  List<FocusNode> get _focusOrder => [
    if (!_starting && _error == null && _hasMultipleAddresses) _switchIpNode,
    if (!_starting) _refreshNode,
    _doneNode,
  ];

  void _focusDefault() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = _session;
      final preferRetry =
          _error != null || (session != null && session.addresses.isEmpty);
      final target = preferRetry ? _refreshNode : _doneNode;
      if (target.canRequestFocus) {
        target.requestFocus();
      } else {
        _doneNode.requestFocus();
      }
    });
  }

  void _cycleAddress(int step) {
    final addresses = _session?.addresses;
    if (addresses == null || addresses.length <= 1) return;
    setState(() {
      _addressIndex = (_addressIndex + step) % addresses.length;
    });
  }

  Object? _onButton(GizletButtonIntent intent) {
    switch (intent.button) {
      case GizletButton.b:
        widget.onClose();
        return true;
      case GizletButton.left:
      case GizletButton.right:
        final nodes = _focusOrder;
        if (nodes.isEmpty) return true;
        final step = intent.button == GizletButton.left ? -1 : 1;
        final current = nodes.indexWhere((node) => node.hasPrimaryFocus);
        final next = current < 0
            ? 0
            : (current + step).clamp(0, nodes.length - 1);
        nodes[next].requestFocus();
        return true;
      case GizletButton.up:
      case GizletButton.down:
        // Trap vertical navigation inside the modal so focus never leaks to
        // AddPage fields or LiveShell tabs behind the scrim.
        return true;
      case GizletButton.a:
        return null;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.72)),
          ),
        ),
        Center(
          child: Actions(
            actions: {
              GizletButtonIntent: CallbackAction<GizletButtonIntent>(
                onInvoke: _onButton,
              ),
            },
            child: FocusScope(
              node: _scopeNode,
              autofocus: true,
              child: Container(
                width: 572,
                height: 350,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Palette.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Palette.outline, width: 1.5),
                ),
                child: _content(),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _content() {
    if (_starting) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
          const SizedBox(height: 12),
          Text(
            strings.qrStarting,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: 140,
            child: _OverlayButton(
              focusNode: _doneNode,
              autofocus: true,
              label: strings.back,
              onActivate: widget.onClose,
            ),
          ),
        ],
      );
    }

    final session = _session;
    if (_error != null || session == null || session.addresses.isEmpty) {
      final offline = _error == null;
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            offline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
            size: 34,
            color: offline ? Palette.muted : Palette.live,
          ),
          const SizedBox(height: 10),
          Text(
            offline ? strings.qrNoNetworkTitle : strings.qrErrorTitle,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              offline ? strings.qrNoNetworkBody : _error!,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: Palette.muted,
                height: 1.38,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 132,
                child: _OverlayButton(
                  focusNode: _refreshNode,
                  primary: true,
                  icon: Icons.refresh_rounded,
                  label: strings.qrRetry,
                  onActivate: _startServer,
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 132,
                child: _OverlayButton(
                  focusNode: _doneNode,
                  label: strings.back,
                  onActivate: widget.onClose,
                ),
              ),
            ],
          ),
        ],
      );
    }

    final addresses = session.addresses;
    final current = addresses[_addressIndex.clamp(0, addresses.length - 1)];
    final url = session.urlFor(current);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 196,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: QrCodeView(data: url, size: 188),
              ),
              const SizedBox(height: 10),
              if (addresses.length > 1)
                FocusCard(
                  focusNode: _switchIpNode,
                  color: Palette.raised,
                  focusColor: Palette.outline,
                  radius: 10,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  onActivate: () => _cycleAddress(1),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.swap_horiz_rounded,
                        size: 14,
                        color: Palette.accent,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          '${current.interfaceName} '
                          '(${_addressIndex + 1}/${addresses.length})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.background,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Palette.outline),
                  ),
                  child: Text(
                    current.interfaceName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: Palette.muted,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.qrTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Palette.success.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: Palette.success.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: Palette.success,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          strings.qrListening,
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Palette.success,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                strings.qrInstruction,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  color: Palette.muted,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Palette.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Palette.outline),
                ),
                child: Text(
                  url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Palette.accent,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Palette.background.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: Palette.outline.withValues(alpha: 0.7),
                    ),
                  ),
                  child: _recentEvents.isEmpty
                      ? Center(
                          child: Text(
                            strings.qrWaiting,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              color: Palette.muted,
                            ),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.qrSyncedCount(_syncedTotal),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Palette.muted,
                              ),
                            ),
                            const SizedBox(height: 5),
                            for (final line in _recentEvents)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.check_circle_rounded,
                                      size: 13,
                                      color: Palette.success,
                                    ),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        line,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Palette.text,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _OverlayButton(
                      focusNode: _refreshNode,
                      icon: Icons.refresh_rounded,
                      label: strings.qrRefresh,
                      onActivate: _startServer,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _OverlayButton(
                      focusNode: _doneNode,
                      primary: true,
                      label: strings.done,
                      onActivate: widget.onClose,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _OverlayButton extends StatelessWidget {
  const _OverlayButton({
    required this.focusNode,
    required this.label,
    required this.onActivate,
    this.icon,
    this.primary = false,
    this.autofocus = false,
  });

  final FocusNode focusNode;
  final String label;
  final VoidCallback onActivate;
  final IconData? icon;
  final bool primary;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return FocusCard(
      focusNode: focusNode,
      autofocus: autofocus,
      color: primary ? Palette.accent : Palette.raised,
      focusColor: primary ? Palette.accent : Palette.outline,
      gradient: primary ? Palette.accentGradient : null,
      borderColor: primary ? Colors.white : Palette.accent,
      radius: 10,
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
      onActivate: onActivate,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: Colors.white),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
