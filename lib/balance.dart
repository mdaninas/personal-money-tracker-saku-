import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'currency.dart';
import 'design.dart';
import 'models.dart';
import 'strings.dart';

class Brand extends StatelessWidget {
  const Brand({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SizedBox.square(dimension: 34, child: CustomPaint(painter: _Wallet())),
      SizedBox(width: 8),
      Text(
        'Saku',
        style: TextStyle(
          color: ink,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -1.15,
        ),
      ),
    ],
  );
}

class _Wallet extends CustomPainter {
  const _Wallet();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 34);
    final paint = Paint()..color = const Color(0xff24C59E);
    canvas.save();
    canvas.translate(0, 11);
    canvas.rotate(-0.34);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1, 0, 26, 16),
        const Radius.circular(4),
      ),
      paint,
    );
    canvas.restore();
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(1, 8, 32, 23),
        const Radius.circular(7),
      ),
      paint..color = primary,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(20, 15, 14, 9),
        const Radius.circular(5),
      ),
      paint..color = paper,
    );
    canvas.drawCircle(const Offset(25, 19.5), 2, paint..color = primary);
  }

  @override
  bool shouldRepaint(_Wallet oldDelegate) => false;
}

class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.book,
    required this.masked,
    required this.onToggle,
  });

  final Book book;
  final bool masked;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final radius = BorderRadius.circular(25);
    return Container(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: const [
          BoxShadow(
            color: Color(0x29513BBF),
            offset: Offset(0, 8),
            blurRadius: 20,
            spreadRadius: -6,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomLeft,
              end: Alignment.topRight,
              colors: [Color(0xff3931AE), Color(0xff5946DC), Color(0xff8065F8)],
            ),
          ),
          child: CustomPaint(
            painter: const _Threads(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          book.period.isRange ? l10n.net : l10n.balance,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Color(0xffF2EFFF),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0x29FFFFFF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          context.currency.code,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .45,
                          ),
                        ),
                      ),
                      IconButton(
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        constraints: const BoxConstraints(
                          minHeight: 40,
                          minWidth: 40,
                        ),
                        tooltip: masked ? l10n.showAmounts : l10n.hideAmounts,
                        onPressed: onToggle,
                        icon: Icon(
                          masked ? LucideIcons.eyeOff : LucideIcons.eye,
                          size: 17,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  FractionallySizedBox(
                    widthFactor: 0.72,
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        masked
                            ? context.maskedMoney
                            : context.money(
                                book.period.isRange ? book.net : book.balance,
                              ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          height: 1.2,
                          letterSpacing: -1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 21),
                  const Divider(height: 1, color: Color(0x3CFFFFFF)),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _total(context, true, book.income)),
                      const SizedBox(width: 16),
                      Expanded(child: _total(context, false, book.expense)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _total(BuildContext context, bool isIncome, int amount) {
    final l10n = context.l10n;
    final color = isIncome ? const Color(0xff88FFD5) : const Color(0xffFFC0A9);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: color.withValues(alpha: .18),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isIncome ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
                size: 14,
                color: color,
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  isIncome ? l10n.income : l10n.expense,
                  style: const TextStyle(
                    color: Color(0xffF3F2FF),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            masked ? context.maskedMoney : context.money(amount),
            style: const TextStyle(
              fontSize: 17,
              color: Colors.white,
              height: 1.3,
              fontWeight: FontWeight.w700,
              letterSpacing: -.3,
            ),
          ),
        ),
      ],
    );
  }
}

// Fine curved lines echo the interlaced printing on banknotes.
class _Threads extends CustomPainter {
  const _Threads();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.save();
    canvas.translate(w * .955, h * .19);
    canvas.scale(w / 355, h / 197);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .85;
    for (int i = 0; i < 48; i++) {
      final t = i / 47;
      canvas.save();
      canvas.translate(23 * t, -18 * t);
      canvas.rotate(-.88 + 1.68 * t);
      paint.color = Color.lerp(
        const Color(0x49E5DDFF),
        const Color(0x88BDFBF3),
        math.sin(math.pi * t),
      )!;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: 190 - 16 * t,
          height: 86 + 32 * t,
        ),
        paint,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Threads oldDelegate) => false;
}
