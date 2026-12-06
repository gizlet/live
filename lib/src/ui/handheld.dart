import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Applies Gizlet handheld rendering constraints to [base]:
/// - disables Material ink splashes and hover/focus washes (`NoSplash`)
/// - removes elevation shadows so Mali-G31 never allocates offscreen blur passes
ThemeData handheldTheme(ThemeData base) {
  return base.copyWith(
    focusColor: Colors.transparent,
    hoverColor: Colors.transparent,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    splashFactory: NoSplash.splashFactory,
    shadowColor: Colors.transparent,
    cardTheme: base.cardTheme.copyWith(
      elevation: 0,
      shadowColor: Colors.transparent,
    ),
    dialogTheme: base.dialogTheme.copyWith(
      elevation: 0,
      shadowColor: Colors.transparent,
    ),
    popupMenuTheme: base.popupMenuTheme.copyWith(
      elevation: 0,
      shadowColor: Colors.transparent,
    ),
  );
}

/// Zero-blur D-pad focus target for Gizlet handhelds.
///
/// Uses a crisp 2 px high-contrast border and a solid surface color step
/// instead of `InkWell` splashes, `AnimatedContainer` blur transitions, or
/// Gaussian `BoxShadow`s.
class HandheldFocusCard extends StatefulWidget {
  const HandheldFocusCard({
    super.key,
    required this.child,
    required this.onActivate,
    this.focusNode,
    this.autofocus = false,
    this.onFocus,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    this.height,
    this.radius = 12,
    this.color = Colors.transparent,
    this.focusColor = Colors.transparent,
    this.borderColor = Colors.white,
    this.unfocusedBorderColor = Colors.transparent,
    this.borderWidth = 2,
    this.gradient,
  });

  final Widget child;
  final VoidCallback onActivate;
  final FocusNode? focusNode;
  final bool autofocus;
  final ValueChanged<bool>? onFocus;
  final EdgeInsetsGeometry padding;
  final double? height;
  final double radius;
  final Color color;
  final Color focusColor;
  final Color borderColor;
  final Color unfocusedBorderColor;
  final double borderWidth;
  final Gradient? gradient;

  @override
  State<HandheldFocusCard> createState() => _HandheldFocusCardState();
}

class _HandheldFocusCardState extends State<HandheldFocusCard> {
  bool focused = false;

  void _handleFocusChange(bool value) {
    if (focused != value) {
      setState(() => focused = value);
    }
    widget.onFocus?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    return Actions(
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onActivate();
            return null;
          },
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) {
            widget.onActivate();
            return null;
          },
        ),
      },
      child: Focus(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onFocusChange: _handleFocusChange,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onActivate,
          child: Container(
            height: widget.height,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: widget.gradient == null
                  ? (focused ? widget.focusColor : widget.color)
                  : null,
              gradient: widget.gradient,
              borderRadius: BorderRadius.circular(widget.radius),
              border: Border.all(
                color: focused
                    ? widget.borderColor
                    : widget.unfocusedBorderColor,
                width: widget.borderWidth,
              ),
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Decorative animation wrapper for Gizlet handhelds.
///
/// Isolates repaints inside a [RepaintBoundary] and throttles ticks to [fps]
/// (default 24 FPS) so static sibling lists and backgrounds do not repaint
/// every vblank.
class HandheldThrottledAnimation extends StatefulWidget {
  const HandheldThrottledAnimation({
    super.key,
    required this.period,
    required this.builder,
    this.active = true,
    this.fps = 24,
    this.child,
  });

  final Duration period;
  final bool active;
  final int fps;
  final Widget? child;
  final Widget Function(BuildContext context, double phase, Widget? child)
  builder;

  @override
  State<HandheldThrottledAnimation> createState() =>
      _HandheldThrottledAnimationState();
}

class _HandheldThrottledAnimationState extends State<HandheldThrottledAnimation>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _phase = ValueNotifier<double>(0);
  Duration _lastEmit = Duration.zero;
  Duration _accumulated = Duration.zero;

  Duration get _frameInterval =>
      Duration(microseconds: (1000000 / widget.fps.clamp(1, 60)).round());

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (widget.active) _ticker.start();
  }

  @override
  void didUpdateWidget(HandheldThrottledAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_ticker.isActive) {
      _lastEmit = Duration.zero;
      _ticker.start();
    } else if (!widget.active && _ticker.isActive) {
      _accumulated += _lastEmit;
      _lastEmit = Duration.zero;
      _ticker.stop();
    }
  }

  void _onTick(Duration elapsed) {
    if (elapsed - _lastEmit < _frameInterval) return;
    _lastEmit = elapsed;
    final periodUs = widget.period.inMicroseconds;
    if (periodUs <= 0) return;
    final totalUs = (_accumulated + elapsed).inMicroseconds;
    _phase.value = (totalUs % periodUs) / periodUs;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _phase,
        builder: widget.builder,
        child: widget.child,
      ),
    );
  }
}
