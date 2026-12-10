import 'package:flutter/material.dart';

import 'theme.dart';

/// Shrinks slightly while pressed, like a real button being pushed.
/// Uses raw pointer events, so it never steals the tap from the child.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (widget.enabled && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Wiremit's pill button. Primary is green with ink text; secondary is
/// cream with a thin ink border. The arrow slides forward when pressed.
class PillButton extends StatefulWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.primary = true,
    this.icon = Icons.arrow_forward,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;
  final IconData? icon;
  final bool busy;

  @override
  State<PillButton> createState() => _PillButtonState();
}

class _PillButtonState extends State<PillButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.busy;
    final background = widget.primary ? WiremitColors.green : WiremitColors.cream;
    return Listener(
      onPointerDown: (_) => setState(() => _down = enabled),
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 120),
        child: AnimatedOpacity(
          opacity: enabled ? 1 : 0.4,
          duration: const Duration(milliseconds: 200),
          child: Material(
            color: background,
            shape: StadiumBorder(
              side: widget.primary ? BorderSide.none : const BorderSide(color: WiremitColors.line),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: enabled ? widget.onPressed : null,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.label,
                        style: const TextStyle(
                          color: WiremitColors.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.busy) ...[
                        const SizedBox(width: 12),
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: WiremitColors.ink),
                        ),
                      ] else if (widget.icon != null) ...[
                        const SizedBox(width: 10),
                        AnimatedSlide(
                          offset: Offset(_down ? 0.35 : 0, 0),
                          duration: const Duration(milliseconds: 160),
                          child: Icon(widget.icon, size: 18, color: WiremitColors.ink),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fades and slides a child up into place. A small delay per item makes
/// a list arrive one row after another.
class FadeSlideIn extends StatelessWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    final delay = (index > 8 ? 8 : index) * 60;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 380 + delay),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: child),
      ),
      child: child,
    );
  }
}

/// A round badge with someone's initials.
class Initials extends StatelessWidget {
  const Initials({super.key, required this.name, this.size = 44, this.selected = false});

  final String name;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+'));
    final letters = parts.take(2).map((p) => p.isEmpty ? '' : p[0].toUpperCase()).join();
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? WiremitColors.green : WiremitColors.greenTint,
      ),
      child: Text(
        letters,
        style: TextStyle(
          color: WiremitColors.ink,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.34,
        ),
      ),
    );
  }
}

/// Coloured status pill: PENDING amber, PAID green, FAILED red, CANCELLED grey.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final String status;

  static const _colors = <String, Color>{
    'PENDING': WiremitColors.pending,
    'PAID': Color(0xFF0E8A0E),
    'FAILED': WiremitColors.failed,
    'CANCELLED': WiremitColors.cancelled,
  };

  static const _backgrounds = <String, Color>{
    'PENDING': Color(0x1FB7791F),
    'PAID': WiremitColors.greenTint,
    'FAILED': Color(0x1AC53030),
    'CANCELLED': Color(0x1A6B7C80),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: _backgrounds[status] ?? const Color(0x1A6B7C80),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: _colors[status] ?? WiremitColors.cancelled,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

/// "1030.00" -> "1,030.00"
String money(String amount) {
  final parts = amount.split('.');
  final whole = parts[0].replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  return parts.length > 1 ? '$whole.${parts[1]}' : whole;
}
