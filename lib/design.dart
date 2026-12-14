import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const ink = Color(0xff1A1C34);
const muted = Color(0xff717589);
const line = Color(0xffE8E9F1);
const paper = Color(0xffF6F7FC);
const primary = Color(0xff5947DC);
const lilac = Color(0xffEFEDFF);
const positive = Color(0xff13B594);
const negative = Color(0xffFF806A);
const greenText = Color(0xff00816B);
const redText = Color(0xffD84D3E);
const hiddenAmount = 'Rp ••••••';

const heading = TextStyle(
  fontSize: 18,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.55,
  color: ink,
);
const label = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: ink);
const detail = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w500,
  color: muted,
);

class Category {
  const Category(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

const _other = Category('Lainnya', LucideIcons.ellipsis, Color(0xff76809D));

const categoriesByKind = {
  'income': {
    'salary': Category(
      'Gaji',
      LucideIcons.briefcaseBusiness,
      Color(0xff069F80),
    ),
    'bonus': Category('Bonus', LucideIcons.gift, Color(0xffEB9051)),
    'business': Category('Usaha', LucideIcons.store, Color(0xff3780DC)),
    'investment': Category(
      'Investasi',
      LucideIcons.chartNoAxesCombined,
      primary,
    ),
    'other': _other,
  },
  'expense': {
    'food': Category('Makanan', LucideIcons.utensils, Color(0xffEE8C35)),
    'transport': Category(
      'Transportasi',
      LucideIcons.carFront,
      Color(0xff4280E6),
    ),
    'shopping': Category('Belanja', LucideIcons.shoppingBag, Color(0xff9960DD)),
    'bills': Category('Tagihan', LucideIcons.receiptText, Color(0xff03A197)),
    'health': Category('Kesehatan', LucideIcons.heartPulse, Color(0xffF35D76)),
    'fun': Category('Hiburan', LucideIcons.popcorn, Color(0xffD45DAA)),
    'education': Category(
      'Pendidikan',
      LucideIcons.graduationCap,
      Color(0xff5664C7),
    ),
    'other': _other,
  },
};

Category categoryFor(String kind, String key) =>
    categoriesByKind[kind]?[key] ?? _other;

const monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String monthLabel(String isoMonth, {bool short = false}) {
  final name = monthNames[int.parse(isoMonth.substring(5, 7)) - 1];
  return short ? name.substring(0, 3) : '$name ${isoMonth.substring(0, 4)}';
}

String isoDate(DateTime value) => value.toIso8601String().substring(0, 10);
String isoMonth(DateTime value) => isoDate(value).substring(0, 7);
String dateLabel(String iso, {bool short = false}) =>
    '${int.parse(iso.substring(8, 10))} ${monthLabel(iso, short: short)}';

String rangeLabel(String start, String end) {
  final last = '${dateLabel(end, short: true)} ${end.substring(0, 4)}';
  if (start == end) return last;
  if (start.substring(0, 7) == end.substring(0, 7)) {
    return '${int.parse(start.substring(8))}–$last';
  }
  final first = dateLabel(start, short: true);
  if (start.substring(0, 4) == end.substring(0, 4)) return '$first – $last';
  return '$first ${start.substring(0, 4)} – $last';
}

String thousands(int n) => n.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
  (m) => '${m[1]}.',
);
String rupiah(int value) =>
    '${value.isNegative ? '−' : ''}Rp${thousands(value.abs())}';

class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {this.selected = false, super.key});
  final Category category;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    width: 44,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(15),
      color: selected ? primary : category.color.withValues(alpha: 0.12),
    ),
    child: Icon(
      category.icon,
      size: 21,
      color: selected ? Colors.white : category.color,
    ),
  );
}
