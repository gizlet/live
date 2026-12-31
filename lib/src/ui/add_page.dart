import 'package:flutter/material.dart';

import '../channel.dart';
import '../lan_import/lan_import.dart';
import '../library.dart';
import 'keyboard.dart';
import 'qr_import_overlay.dart';
import 'strings.dart';
import 'theme.dart';

enum _Field { name, url }

class AddPage extends StatefulWidget {
  const AddPage({
    super.key,
    required this.library,
    required this.onToast,
    required this.onAdded,
    this.lanImportStarter,
  });

  final ChannelLibrary library;
  final ValueChanged<String> onToast;
  final ValueChanged<Channel> onAdded;
  final LanImportStarter? lanImportStarter;

  @override
  State<AddPage> createState() => _AddPageState();
}

class _AddPageState extends State<AddPage> {
  String name = '';
  String url = '';
  ChannelKind kind = ChannelKind.tv;
  _Field? editing;
  bool scanning = false;
  String? error;
  final nameNode = FocusNode(debugLabel: 'name');
  final urlNode = FocusNode(debugLabel: 'url');
  final qrNode = FocusNode(debugLabel: 'scan qr');
  final importTvNode = FocusNode(debugLabel: 'import tv');
  final importRadioNode = FocusNode(debugLabel: 'import radio');

  bool get _canQrImport =>
      widget.lanImportStarter != null || LanImportServer.isSupported;

  @override
  void dispose() {
    nameNode.dispose();
    urlNode.dispose();
    qrNode.dispose();
    importTvNode.dispose();
    importRadioNode.dispose();
    super.dispose();
  }

  void open(_Field field) => setState(() {
    editing = field;
    scanning = false;
    error = null;
  });

  void close() {
    final field = editing;
    setState(() => editing = null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      (field == _Field.name ? nameNode : urlNode).requestFocus();
    });
  }

  void openQr() => setState(() {
    editing = null;
    scanning = true;
    error = null;
  });

  void closeQr() {
    setState(() => scanning = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && qrNode.canRequestFocus) qrNode.requestFocus();
    });
  }

  Future<void> save() async {
    final result = await widget.library.addStream(
      url: url,
      name: name,
      kind: kind,
    );
    if (!mounted) return;
    switch (result.status) {
      case AddChannelStatus.added:
        widget.onAdded(result.channel!);
      case AddChannelStatus.invalidUrl:
        setState(() => error = strings.invalidUrl);
      case AddChannelStatus.duplicate:
        setState(() => error = strings.duplicate);
    }
  }

  Future<void> importPlaylist(ChannelKind fallback) async {
    final summary = await widget.library.importPlaylist(fallback: fallback);
    if (!mounted) return;
    widget.onToast(
      summary == null ? strings.importMissing : strings.importResult(summary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final importPath = widget.library.importPath;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.addTitle,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.addSubtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Palette.muted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _FieldTile(
                      focusNode: nameNode,
                      icon: Icons.label_outline_rounded,
                      label: strings.name,
                      value: name,
                      placeholder: strings.namePlaceholder,
                      onActivate: () => open(_Field.name),
                    ),
                    const SizedBox(height: 8),
                    _FieldTile(
                      focusNode: urlNode,
                      icon: Icons.link_rounded,
                      label: strings.url,
                      value: url,
                      placeholder: strings.urlPlaceholder,
                      onActivate: () => open(_Field.url),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      strings.type,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Palette.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (final option in ChannelKind.values) ...[
                          Expanded(
                            child: _KindOption(
                              kind: option,
                              selected: kind == option,
                              onActivate: () => setState(() => kind = option),
                            ),
                          ),
                          if (option != ChannelKind.values.last)
                            const SizedBox(width: 8),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    FocusCard(
                      gradient: Palette.accentGradient,
                      borderColor: Colors.white,
                      radius: 14,
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      onActivate: save,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.add_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            strings.save,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 14,
                            color: Palette.live,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              error!,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Palette.live,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.only(top: 8),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(
                            color: Palette.outline.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(
                              Icons.verified_outlined,
                              size: 13,
                              color: Palette.accent,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              strings.aboutBody,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                color: Palette.muted,
                                height: 1.32,
                              ),
                            ),
                          ),
                        ],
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
                    _InfoCard(
                      icon: Icons.qr_code_2_rounded,
                      title: strings.qrTitle,
                      children: [
                        Text(
                          _canQrImport ? strings.qrHint : strings.qrWebHint,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Palette.muted,
                            height: 1.32,
                          ),
                        ),
                        if (_canQrImport) ...[
                          const SizedBox(height: 8),
                          FocusCard(
                            focusNode: qrNode,
                            gradient: Palette.accentGradient,
                            borderColor: Colors.white,
                            radius: 10,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            onActivate: openQr,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.qr_code_rounded,
                                  size: 15,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    strings.qrOpenButton,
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
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    _InfoCard(
                      icon: Icons.playlist_add_rounded,
                      title: strings.importTitle,
                      children: [
                        Text(
                          importPath == null
                              ? strings.importWebHint
                              : strings.importHint,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Palette.muted,
                            height: 1.32,
                          ),
                        ),
                        if (importPath != null) ...[
                          const SizedBox(height: 5),
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Palette.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              importPath,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: Palette.text,
                                height: 1.28,
                              ),
                            ),
                          ),
                          const SizedBox(height: 7),
                          _ImportButton(
                            focusNode: importTvNode,
                            icon: Icons.live_tv_rounded,
                            label: strings.importTvButton,
                            onActivate: () => importPlaylist(ChannelKind.tv),
                          ),
                          const SizedBox(height: 5),
                          _ImportButton(
                            focusNode: importRadioNode,
                            icon: Icons.radio_rounded,
                            label: strings.importRadioButton,
                            onActivate: () => importPlaylist(ChannelKind.radio),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (scanning)
          Positioned.fill(
            child: QrImportOverlay(
              library: widget.library,
              onClose: closeQr,
              onToast: widget.onToast,
              starter: widget.lanImportStarter,
            ),
          ),
        if (editing != null) ...[
          Positioned.fill(
            child: GestureDetector(
              onTap: close,
              child: const ColoredBox(color: Colors.black54),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: OnScreenKeyboard(
              key: ValueKey(editing),
              label: editing == _Field.name ? strings.name : strings.url,
              value: editing == _Field.name ? name : url,
              placeholder: editing == _Field.name
                  ? strings.namePlaceholder
                  : strings.urlPlaceholder,
              onChanged: (value) => setState(() {
                if (editing == _Field.name) {
                  name = value;
                } else {
                  url = value;
                }
              }),
              onDone: close,
            ),
          ),
        ],
      ],
    );
  }
}

class _FieldTile extends StatelessWidget {
  const _FieldTile({
    required this.focusNode,
    required this.icon,
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onActivate,
  });

  final FocusNode focusNode;
  final IconData icon;
  final String label;
  final String value;
  final String placeholder;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    return FocusCard(
      focusNode: focusNode,
      radius: 12,
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      onActivate: onActivate,
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Palette.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: Palette.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Palette.muted,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value.isEmpty ? placeholder : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: value.isEmpty
                        ? Palette.muted.withValues(alpha: 0.7)
                        : Palette.text,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.keyboard_rounded, size: 16, color: Palette.muted),
        ],
      ),
    );
  }
}

class _KindOption extends StatelessWidget {
  const _KindOption({
    required this.kind,
    required this.selected,
    required this.onActivate,
  });

  final ChannelKind kind;
  final bool selected;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final tv = kind == ChannelKind.tv;
    final color = selected ? Colors.white : Palette.muted;
    return FocusCard(
      radius: 12,
      color: selected
          ? Palette.accent.withValues(alpha: 0.28)
          : Palette.surface,
      focusColor: selected
          ? Palette.accent.withValues(alpha: 0.4)
          : Palette.raised,
      padding: const EdgeInsets.symmetric(vertical: 9),
      onActivate: onActivate,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            tv ? Icons.live_tv_rounded : Icons.radio_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            tv ? strings.tv : strings.radio,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          if (selected) ...[
            const SizedBox(width: 6),
            const Icon(
              Icons.check_circle_rounded,
              size: 14,
              color: Colors.white,
            ),
          ],
        ],
      ),
    );
  }
}

class _ImportButton extends StatelessWidget {
  const _ImportButton({
    required this.focusNode,
    required this.icon,
    required this.label,
    required this.onActivate,
  });

  final FocusNode focusNode;
  final IconData icon;
  final String label;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    return FocusCard(
      focusNode: focusNode,
      color: Palette.raised,
      focusColor: Palette.outline,
      radius: 10,
      padding: const EdgeInsets.symmetric(vertical: 8),
      onActivate: onActivate,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 15, color: Palette.text),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.children,
  });

  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Palette.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.outline.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: Palette.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ...children,
        ],
      ),
    );
  }
}
