import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../theme.dart';

/// Фото цели: картинка с сайта магазина (https://…) или своё фото (data:image/…;base64,…).
/// Если фото нет или оно не загрузилось — показывает значок цели.
class GoalImage extends StatelessWidget {
  final String image;
  final String icon;
  final double size;
  const GoalImage({super.key, required this.image, required this.icon, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
          color: context.cs.primary.withValues(alpha: .12), borderRadius: BorderRadius.circular(size * .3)),
      child: Icon(goalIcons[icon] ?? Icons.flag_outlined, color: context.cs.primary, size: size * .5),
    );
    Widget? img;
    if (image.startsWith('data:image')) {
      try {
        final bytes = base64Decode(image.substring(image.indexOf(',') + 1));
        img = Image.memory(bytes, fit: BoxFit.cover, width: size, height: size, gaplessPlayback: true);
      } catch (_) {}
    } else if (image.startsWith('https://')) {
      img = Image.network(
        image,
        fit: BoxFit.cover,
        width: size,
        height: size,
        // Сайты магазинов не дают читать картинки из чужого кода (CORS) — в браузере показываем через <img>.
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (c, child, p) => p == null ? child : fallback,
      );
    }
    if (img == null) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .3),
      child: Container(color: Colors.white, width: size, height: size, child: img),
    );
  }
}
