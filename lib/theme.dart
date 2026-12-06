import 'package:material_ui/material_ui.dart';

const kPrimary = Color(0xFF0B5D50);
const kAmber = Color(0xFFE8962E);
const kRed = Color(0xFFD64545);
const kGreen = Color(0xFF1E9B6E);

/// Дополнительные цвета, которых нет в ColorScheme.
class QColors extends ThemeExtension<QColors> {
  final Color card;
  final Color muted;
  final Color tipBg;
  final Color hero; // фон карточки баланса
  final Color chip;
  const QColors({
    required this.card,
    required this.muted,
    required this.tipBg,
    required this.hero,
    required this.chip,
  });

  @override
  QColors copyWith({Color? card, Color? muted, Color? tipBg, Color? hero, Color? chip}) =>
      QColors(
        card: card ?? this.card,
        muted: muted ?? this.muted,
        tipBg: tipBg ?? this.tipBg,
        hero: hero ?? this.hero,
        chip: chip ?? this.chip,
      );

  @override
  QColors lerp(QColors? other, double t) => t < .5 ? this : (other ?? this);
}

extension QX on BuildContext {
  QColors get q => Theme.of(this).extension<QColors>()!;
  ColorScheme get cs => Theme.of(this).colorScheme;
}

ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final bg = dark ? const Color(0xFF0D1412) : const Color(0xFFF3F5F4);
  final card = dark ? const Color(0xFF16201D) : Colors.white;
  final text = dark ? const Color(0xFFE7EEEB) : const Color(0xFF10201C);
  final primary = dark ? const Color(0xFF2FA38D) : kPrimary;
  final cs = ColorScheme.fromSeed(seedColor: kPrimary, brightness: b).copyWith(
    primary: primary,
    onPrimary: Colors.white,
    secondary: kAmber,
    surface: bg,
    onSurface: text,
    error: kRed,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: cs, brightness: b, fontFamily: 'Manrope');
  return base.copyWith(
    scaffoldBackgroundColor: bg,
    textTheme: base.textTheme.apply(fontFamilyFallback: const ['NotoSans'], bodyColor: text, displayColor: text),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: card,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: dark ? const Color(0xFF2A3833) : const Color(0xFFDDE3E0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: dark ? const Color(0xFF2A3833) : const Color(0xFFDDE3E0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: primary, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dark ? const Color(0xFF1F7F6D) : kPrimary,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSans'], fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: text,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide(color: dark ? const Color(0xFF2A3833) : const Color(0xFFDDE3E0)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['NotoSans'], fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    extensions: [
      QColors(
        card: card,
        muted: dark ? const Color(0xFF8FA39C) : const Color(0xFF6B7B76),
        tipBg: dark ? const Color(0xFF2A2215) : const Color(0xFFFDF3E4),
        hero: dark ? const Color(0xFF12493F) : kPrimary,
        chip: dark ? const Color(0xFF1D2925) : const Color(0xFFE6EBE9),
      ),
    ],
  );
}

/// 248500 -> «248 500 ₸»
String money(num v, {bool sign = false, bool symbol = true}) {
  final neg = v < 0;
  final n = v.abs().round().toString();
  final b = StringBuffer();
  for (var i = 0; i < n.length; i++) {
    if (i > 0 && (n.length - i) % 3 == 0) b.write(' ');
    b.write(n[i]);
  }
  final s = '${neg ? '−' : (sign && v > 0 ? '+' : '')}$b';
  return symbol ? '$s ₸' : s;
}

class QCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;
  const QCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? context.q.card,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class Segmented extends StatelessWidget {
  final List<String> labels;
  final int value;
  final ValueChanged<int> onChanged;
  final Color? activeText;
  const Segmented({super.key, required this.labels, required this.value, required this.onChanged, this.activeText});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: context.q.chip, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: i == value ? context.q.card : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: i == value
                        ? [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 6, offset: const Offset(0, 2))]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontWeight: i == value ? FontWeight.w700 : FontWeight.w500,
                      color: i == value ? (activeText ?? context.cs.onSurface) : context.q.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
