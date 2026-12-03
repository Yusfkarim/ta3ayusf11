import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Real-3D pressable primitives (round 11).
///
/// Performance rules kept everywhere here:
/// * Press feedback animates ONLY scale (transform) over 150ms easeOut.
/// * Shadows are STATIC lists — the pressed state swaps instantly between
///   two static shadow sets; blurRadius is never animated.
/// * Entrance animates ONLY opacity + a translate transform, staggered.
/// * No BackdropFilter, no layout animations, no per-frame work.

/// Soft specular line near the top edge of a raised surface — the
/// claymorphism "light from above" highlight. Drawn as an overlay
/// (never as a non-uniform Border, which Flutter forbids with a
/// borderRadius) and pointer-transparent so it never blocks taps.
class TopHighlight extends StatelessWidget {
  const TopHighlight({super.key, this.inset = 20, this.top = 1.5});

  final double inset;
  final double top;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        height: 2,
        margin: EdgeInsets.only(left: inset, right: inset, top: top),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(2),
          gradient: LinearGradient(
            colors: [
              Colors.white.withOpacity(0),
              Colors.white.withOpacity(0.85),
              Colors.white.withOpacity(0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Wraps any child (typically a card built with an [AppDesign] decoration)
/// and scales it to [AppDesign.pressScale] while pressed, swapping the
/// decoration to its pressed variant instantly.
///
/// Uses a [Listener] (not a [GestureDetector]) so it composes with the
/// child's own InkWell / onTap without stealing taps.
class Pressable3D extends StatefulWidget {
  const Pressable3D({
    super.key,
    required this.child,
    required this.decoration,
    required this.pressedDecoration,
    this.enabled = true,
  });

  final Widget child;
  final BoxDecoration decoration;
  final BoxDecoration pressedDecoration;
  final bool enabled;

  @override
  State<Pressable3D> createState() => _Pressable3DState();
}

class _Pressable3DState extends State<Pressable3D> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? AppDesign.pressScale : 1.0,
        duration: AppDesign.pressDuration,
        curve: Curves.easeOut,
        child: Container(
          decoration: _pressed ? widget.pressedDecoration : widget.decoration,
          child: Stack(
            children: [
              widget.child,
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: TopHighlight(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Glossy raised pill button: glossy gradient (light top -> saturated
/// orange body -> darker bottom edge), light top edge, two-layer shadow.
/// Press: scale to 0.97 in 150ms + instantly swapped reduced shadows.
class RaisedPillButton extends StatefulWidget {
  const RaisedPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.gradient = AppDesign.glossyButtonGradient,
    this.height = 56,
    this.width,
    this.isLoading = false,
    this.textStyle,
    this.isDark = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final LinearGradient gradient;
  final double height;
  final double? width;
  final bool isLoading;
  final TextStyle? textStyle;
  final bool isDark;

  @override
  State<RaisedPillButton> createState() => _RaisedPillButtonState();
}

class _RaisedPillButtonState extends State<RaisedPillButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (widget.onPressed == null || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.isLoading;
    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? AppDesign.pressScale : 1.0,
        duration: AppDesign.pressDuration,
        curve: Curves.easeOut,
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: AppDesign.pillButtonDecoration(
            gradient: widget.gradient,
            pressed: _pressed,
            isDark: widget.isDark,
          ),
          child: Stack(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: enabled ? widget.onPressed : null,
                  borderRadius:
                      BorderRadius.circular(AppDesign.radiusPill),
                  splashColor: Colors.white.withOpacity(0.25),
                  highlightColor: Colors.white.withOpacity(0.08),
                  child: Center(
                    child: widget.isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.icon != null) ...[
                                Icon(widget.icon,
                                    color: Colors.white, size: 20),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Text(
                                  widget.label,
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                  style: widget.textStyle ??
                                      const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: TopHighlight(inset: 24),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// L1 raised card with the central 3D card decoration. Wrap in
/// [Pressable3D] at the call site when the card itself is tappable.
class RaisedCard extends StatelessWidget {
  const RaisedCard({
    super.key,
    required this.child,
    this.isDark = false,
    this.radius = AppDesign.radiusLg,
    this.margin,
    this.padding,
  });

  final Widget child;
  final bool isDark;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: AppDesign.cardDecoration(isDark: isDark, radius: radius),
      child: Stack(
        children: [
          child,
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: TopHighlight(),
          ),
        ],
      ),
    );
  }
}

/// Staggered fade + slide entrance (transform + opacity only).
/// [index] staggers the start by index * [AppDesign.entranceStagger].
class Entrance3D extends StatefulWidget {
  const Entrance3D({
    super.key,
    required this.child,
    this.index = 0,
  });

  final Widget child;
  final int index;

  @override
  State<Entrance3D> createState() => _Entrance3DState();
}

class _Entrance3DState extends State<Entrance3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDesign.entranceDuration,
    );
    _opacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _slide = Tween<double>(
      begin: AppDesign.entranceSlide,
      end: 0.0,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    Future.delayed(
      AppDesign.entranceStagger * widget.index,
      () {
        if (mounted) _controller.forward();
      },
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: _opacity.value,
          child: Transform.translate(
            offset: Offset(0, _slide.value),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
