import 'package:flutter/material.dart';

import 'models.dart';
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
    if (mounted && widget.enabled && _down != down) setState(() => _down = down);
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

  void _press(bool down) {
    if (mounted && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !widget.busy;
    final background = widget.primary ? WiremitColors.green : WiremitColors.surface;
    final foreground = widget.primary ? WiremitColors.ink : WiremitColors.text;
    return Listener(
      onPointerDown: (_) => _press(enabled),
      onPointerUp: (_) => _press(false),
      onPointerCancel: (_) => _press(false),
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
                      Flexible(
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: foreground,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (widget.busy) ...[
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
                        ),
                      ] else if (widget.icon != null) ...[
                        const SizedBox(width: 10),
                        AnimatedSlide(
                          offset: Offset(_down ? 0.35 : 0, 0),
                          duration: const Duration(milliseconds: 160),
                          child: Icon(widget.icon, size: 18, color: foreground),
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
          color: selected ? WiremitColors.ink : WiremitColors.text,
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
    'PAID': WiremitColors.mint,
    'FAILED': WiremitColors.failed,
    'CANCELLED': WiremitColors.cancelled,
  };

  static const _backgrounds = <String, Color>{
    'PENDING': Color(0x29F7C266),
    'PAID': WiremitColors.greenTint,
    'FAILED': Color(0x29FF8A8A),
    'CANCELLED': Color(0x29B8C7CA),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: _backgrounds[status] ?? const Color(0x29B8C7CA),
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

/// Whole cents from an API money string: "103.00" -> 10300.
int cents(String amount) => (double.parse(amount) * 100).round();

/// "10300" cents -> "103.00"
String fromCents(int value) => (value / 100).toStringAsFixed(2);

/// A Wiremit sending-account card: ink with a green glow, the wordmark,
/// the customer's name and their customer number.
class WalletCard extends StatelessWidget {
  const WalletCard({super.key, required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 188,
      decoration: BoxDecoration(
        gradient: cardGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: greenGlow,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -60,
              top: -70,
              child: Container(
                width: 220,
                height: 220,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(color: WiremitColors.ink, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'wiremit',
                        style: TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w800, fontSize: 17),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0x55022731)),
                        ),
                        child: const Text(
                          'USD',
                          style: TextStyle(color: WiremitColors.ink, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Text(
                    'SENDING ACCOUNT',
                    style: TextStyle(color: Color(0xB3022731), fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    customer.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: WiremitColors.ink, fontSize: 22, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text(
                        '•••• ${customer.id.toString().padLeft(4, '0')}',
                        style: const TextStyle(color: Color(0xE6022731), fontSize: 14, letterSpacing: 2, fontFeatures: tabular),
                      ),
                      const SizedBox(width: 12),
                      // Shrinks with "..." on small screens instead of spilling off the card.
                      const Expanded(
                        child: Text(
                          '3% fee · min USD 2.00',
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: WiremitColors.cream, fontSize: 11, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A round action button with a label underneath, like a wallet app's
/// quick actions. The filled one is the main action.
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? WiremitColors.green : WiremitColors.surface,
                border: filled ? null : Border.all(color: WiremitColors.line),
              ),
              child: Icon(icon, color: filled ? WiremitColors.ink : WiremitColors.text, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: WiremitColors.text, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colours for each status, used by the breakdown bar and rows.
const statusColors = <String, Color>{
  'PAID': WiremitColors.green,
  'PENDING': WiremitColors.pending,
  'FAILED': WiremitColors.failed,
  'CANCELLED': WiremitColors.cancelled,
};

/// An amount the way a banking app shows it: a small "USD", the whole
/// number large, and the cents smaller. "1030.00" shows as USD 1,030.00.
class MoneyText extends StatelessWidget {
  const MoneyText(this.amount, {super.key, this.size = 16, this.color = WiremitColors.text});

  final String amount;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final formatted = money(amount);
    final dot = formatted.indexOf('.');
    final whole = dot < 0 ? formatted : formatted.substring(0, dot);
    final cents = dot < 0 ? '' : formatted.substring(dot);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'USD ',
            style: TextStyle(
              fontSize: size * 0.55,
              color: WiremitColors.muted,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
          TextSpan(text: whole, style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.w800)),
          TextSpan(
            text: cents,
            style: TextStyle(fontSize: size * 0.62, color: color.withAlpha(190), fontWeight: FontWeight.w700),
          ),
        ],
      ),
      style: const TextStyle(fontFeatures: tabular),
    );
  }
}
