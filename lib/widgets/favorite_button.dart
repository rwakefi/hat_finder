import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/product_view.dart';
import '../services/favorites_store.dart';
import '../theme/app_colors.dart';

/// Heart that saves or removes a hat. Rebuilds itself when the saved list
/// changes anywhere in the app.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    super.key,
    required this.product,
    this.size = 34,
    this.showBackground = true,
  });

  final ProductView product;
  final double size;
  final bool showBackground;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<SavedHat>>(
      valueListenable: FavoritesStore.saved,
      builder: (context, _, __) {
        final isSaved = FavoritesStore.isSaved(product.id);
        return Semantics(
          button: true,
          toggled: isSaved,
          label: isSaved
              ? 'Remove ${product.title} from saved hats'
              : 'Save ${product.title}',
          child: Material(
            color: showBackground
                ? Colors.white.withValues(alpha: 0.92)
                : Colors.transparent,
            shape: const CircleBorder(),
            elevation: showBackground ? 1 : 0,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () {
                HapticFeedback.selectionClick();
                FavoritesStore.toggle(product);
              },
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(
                  isSaved
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: size * 0.56,
                  color: isSaved
                      ? const Color(0xFFC2453D)
                      : AppColors.espresso.withValues(alpha: 0.7),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
