import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/favorites_store.dart';
import '../services/shopify_service.dart';
import '../theme/app_colors.dart';
import '../utils/storefront_links.dart';
import 'product_detail_screen.dart';

/// Hats the person has hearted. Works offline from what was stored when
/// each hat was saved; tapping one opens the live product page.
class SavedHatsScreen extends StatefulWidget {
  const SavedHatsScreen({super.key, this.onFindHats});

  /// Shown on the empty state so people have somewhere to go.
  final VoidCallback? onFindHats;

  @override
  State<SavedHatsScreen> createState() => _SavedHatsScreenState();
}

class _SavedHatsScreenState extends State<SavedHatsScreen> {
  @override
  void initState() {
    super.initState();
    FavoritesStore.load();
  }

  Future<void> _open(SavedHat hat) async {
    dynamic product;
    try {
      final catalog = await ShopifyService.fetchFullProducts();
      for (final candidate in catalog) {
        if (candidate['id']?.toString() == hat.id) {
          product = candidate;
          break;
        }
      }
    } catch (_) {
      // Offline and nothing cached: fall through to the web page.
    }
    if (!mounted) return;

    if (product != null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(product: product),
        ),
      );
      return;
    }

    final url = hat.url;
    if (url != null && url.isNotEmpty) {
      await StorefrontLinks.openProductPage(context,
          url: url, title: hat.title);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('This hat is no longer in the catalog.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: canPop
            ? IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: Text(
          'SAVED HATS',
          style: GoogleFonts.montserrat(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
            color: AppColors.espresso,
          ),
        ),
      ),
      body: ValueListenableBuilder<List<SavedHat>>(
        valueListenable: FavoritesStore.saved,
        builder: (context, hats, _) {
          if (hats.isEmpty) return _buildEmpty();
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: hats.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) => _SavedHatTile(
                  hat: hats[i],
                  onTap: () => _open(hats[i]),
                  onRemove: () => FavoritesStore.remove(hats[i].id),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.favorite_border_rounded,
              size: 48,
              color: AppColors.espresso.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 18),
            Text(
              'No saved hats yet',
              style: GoogleFonts.playfairDisplay(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: AppColors.espresso,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap the heart on any hat to keep it here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.montserrat(
                fontSize: 14,
                height: 1.5,
                color: AppColors.espresso.withValues(alpha: 0.6),
              ),
            ),
            if (widget.onFindHats != null) ...[
              const SizedBox(height: 24),
              FilledButton(
                onPressed: widget.onFindHats,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.espresso,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
                child: Text(
                  'FIND MY HAT',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SavedHatTile extends StatelessWidget {
  const _SavedHatTile({
    required this.hat,
    required this.onTap,
    required this.onRemove,
  });

  final SavedHat hat;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final image = hat.imageUrl;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 76,
                  height: 76,
                  child: image == null || image.isEmpty
                      ? const ColoredBox(color: AppColors.banner)
                      : Image.network(
                          image,
                          fit: BoxFit.contain,
                          cacheWidth: 228,
                          errorBuilder: (_, __, ___) =>
                              const ColoredBox(color: AppColors.banner),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (hat.vendor != null && hat.vendor!.isNotEmpty)
                      Text(
                        hat.vendor!.toUpperCase(),
                        style: GoogleFonts.montserrat(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: AppColors.turquoise,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      hat.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.montserrat(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: AppColors.espresso,
                      ),
                    ),
                    if (hat.price != null && hat.price!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        hat.price!,
                        style: GoogleFonts.montserrat(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.espresso.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove from saved hats',
                icon: const Icon(
                  Icons.favorite_rounded,
                  color: Color(0xFFC2453D),
                ),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
