import 'package:flutter/material.dart';

import '../channel.dart';

abstract final class Palette {
  static const background = Color(0xFF0A0D16);
  static const surface = Color(0xFF141A29);
  static const raised = Color(0xFF1D2539);
  static const outline = Color(0xFF2A3350);
  static const text = Color(0xFFF3F5FB);
  static const muted = Color(0xFF8C95AD);
  static const accent = Color(0xFF6C8CFF);
  static const accentAlt = Color(0xFFB45CFF);
  static const live = Color(0xFFFF4D61);
  static const success = Color(0xFF3DDC97);

  static const accentGradient = LinearGradient(
    colors: [accent, accentAlt],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

ThemeData liveTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    colorSchemeSeed: Palette.accent,
    useMaterial3: true,
    fontFamily: 'Inter',
    fontFamilyFallback: const ['DroidSansFallback'],
  );
  return base.copyWith(
    scaffoldBackgroundColor: Palette.background,
    focusColor: Colors.transparent,
    hoverColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    textTheme: base.textTheme.apply(
      bodyColor: Palette.text,
      displayColor: Palette.text,
    ),
  );
}

class ChannelBadge extends StatelessWidget {
  const ChannelBadge({super.key, required this.channel, this.size = 36});

  final Channel channel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Color(channel.color);
    final text = channel.badgeText;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          colors: [color, Color.lerp(color, Colors.black, 0.35)!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.12),
        child: FittedBox(
          child: Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ),
    );
  }
}

class ButtonGlyph extends StatelessWidget {
  const ButtonGlyph(
    this.label, {
    super.key,
    this.color = Palette.accent,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final round = icon != null || label.length == 1;
    return Container(
      height: 16,
      constraints: const BoxConstraints(minWidth: 16),
      padding: EdgeInsets.symmetric(horizontal: round ? 0 : 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        border: Border.all(color: color.withValues(alpha: 0.8)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: icon != null
          ? Icon(icon, size: 12, color: color)
          : Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
    );
  }
}

/// A focus-aware surface used for every D-pad target in the app.
class FocusCard extends StatefulWidget {
  const FocusCard({
    super.key,
    required this.child,
    required this.onActivate,
    this.focusNode,
    this.autofocus = false,
    this.onFocus,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    this.radius = 12,
    this.color = Palette.surface,
    this.focusColor = Palette.raised,
    this.borderColor = Palette.accent,
    this.gradient,
  });

  final Widget child;
  final VoidCallback onActivate;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<bool>? onFocus;
  final EdgeInsets padding;
  final double radius;
  final Color color;
  final Color focusColor;
  final Color borderColor;
  final Gradient? gradient;

  @override
  State<FocusCard> createState() => _FocusCardState();
}

class _FocusCardState extends State<FocusCard> {
  bool focused = false;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      borderRadius: BorderRadius.circular(widget.radius),
      onTap: widget.onActivate,
      onFocusChange: (value) {
        setState(() => focused = value);
        widget.onFocus?.call(value);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: widget.gradient == null
              ? (focused ? widget.focusColor : widget.color)
              : null,
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(widget.radius),
          border: Border.all(
            color: focused ? widget.borderColor : Colors.transparent,
            width: 2,
          ),
          boxShadow: focused
              ? [
                  BoxShadow(
                    color: widget.borderColor.withValues(alpha: 0.28),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: widget.child,
      ),
    );
  }
}
