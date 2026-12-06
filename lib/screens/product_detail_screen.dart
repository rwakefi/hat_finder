import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/hat_size.dart';
import '../models/head_shape_profile.dart';
import '../models/product_view.dart';
import '../services/fit_profile_store.dart';
import '../theme/app_colors.dart';
import '../utils/storefront_links.dart';
import '../widgets/favorite_button.dart';

/// In-app page for one hat: photos, price, specs, colours and sizes with
/// stock. Buying still happens on moonridgecompany.com, opened on the exact
/// colour and size chosen here.
class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
    this.initialColor,
  });

  final dynamic product;
  final String? initialColor;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late final ProductView _product = ProductView(widget.product);
  final PageController _gallery = PageController();
  int _photo = 0;
  String? _color;
  String? _size;

  HatSizeEstimate? get _mySize =>
      FitProfileStore.current.value?.measurement?.sizeEstimate;
  HeadShapeProfile? get _shape => FitProfileStore.current.value?.shape;

  @override
  void initState() {
    super.initState();
    final colors = _product.colors;
    if (colors.isNotEmpty) {
      _color = colors.contains(widget.initialColor)
          ? widget.initialColor
          : colors.firstWhere(
              (c) => _product.isAvailable(color: c),
              orElse: () => colors.first,
            );
    }
    _size = _defaultSize();
  }

  @override
  void dispose() {
    _gallery.dispose();
    super.dispose();
  }

  /// Preselects the person's own size when this hat has it in stock.
  String? _defaultSize() {
    final mine = _mySize;
    final sizes = _product.sizes;
    if (sizes.length == 1) return sizes.single;
    if (mine == null) return null;
    for (final size in sizes) {
      if (mine.matchesSizeLabel(size) &&
          _product.isAvailable(color: _color, size: size)) {
        return size;
      }
    }
    return null;
  }

  VariantView? get _variant {
    if (_color == null && _size == null) return null;
    return _product.variantFor(color: _color, size: _size);
  }

  bool get _needsSize => _product.sizes.length > 1 && _size == null;

  bool get _selectionAvailable => _needsSize
      ? _product.isAvailable(color: _color)
      : _product.isAvailable(color: _color, size: _size);

  String get _priceText {
    final price = _variant?.price;
    if (price != null && !_needsSize) return '\$${price.toStringAsFixed(2)}';
    return _product.priceLabel;
  }

  Future<void> _buy() async {
    final base = _product.url;
    if (base == null || base.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product link is unavailable.')),
      );
      return;
    }
    final variant = _variant;
    final url = variant != null && variant.id.isNotEmpty
        ? StorefrontLinks.withVariant(base, variant.id)
        : base;
    await StorefrontLinks.openProductPage(
      context,
      url: url,
      title: _product.title,
    );
  }

  Future<void> _copyLink() async {
    final url = _product.url;
    if (url == null) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Link copied. Paste it into a message to share.'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = _product.imageUrls;
    final goodFit = _shape?.favorsCrown(_product.crownShape) ?? false;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          if (_product.url != null)
            IconButton(
              tooltip: 'Copy link to share',
              icon: const Icon(Icons.ios_share_rounded, size: 22),
              onPressed: _copyLink,
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Center(
              child: FavoriteButton(
                product: _product,
                size: 40,
                showBackground: false,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildGallery(images),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (_product.vendor.isNotEmpty)
                                Text(
                                  _product.vendor.toUpperCase(),
                                  style: _eyebrow,
                                ),
                              const SizedBox(height: 6),
                              Text(
                                _product.title,
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                  color: AppColors.espresso,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    _priceText,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.turquoise,
                                    ),
                                  ),
                                  const Spacer(),
                                  if (goodFit) _buildGoodFitPill(),
                                ],
                              ),
                              if (_product.colors.length > 1) ...[
                                const SizedBox(height: 22),
                                _buildOptionGroup(
                                  label: 'COLOR',
                                  selected: _color,
                                  values: _product.colors,
                                  available: (c) =>
                                      _product.isAvailable(color: c),
                                  onSelected: (c) => setState(() {
                                    _color = c;
                                    // Re-pick my size when none is chosen
                                    // or this color lacks the chosen one.
                                    if (_size == null ||
                                        !_product.isAvailable(
                                          color: c,
                                          size: _size,
                                        )) {
                                      _size = _defaultSize();
                                    }
                                  }),
                                ),
                              ],
                              if (_product.sizes.length > 1) ...[
                                const SizedBox(height: 22),
                                _buildOptionGroup(
                                  label: 'SIZE',
                                  selected: _size,
                                  values: _product.sizes,
                                  available: (s) => _product.isAvailable(
                                    color: _color,
                                    size: s,
                                  ),
                                  highlight: (s) =>
                                      _mySize?.matchesSizeLabel(s) ?? false,
                                  onSelected: (s) => setState(() => _size = s),
                                ),
                                if (_mySize != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Your size is about ${_mySize!.label}.',
                                    style: GoogleFonts.montserrat(
                                      fontSize: 12,
                                      color: AppColors.espresso
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ],
                              if (_product.specs.isNotEmpty) ...[
                                const SizedBox(height: 26),
                                Text('DETAILS', style: _eyebrow),
                                const SizedBox(height: 8),
                                _buildSpecs(),
                              ],
                              if (_product.description.isNotEmpty) ...[
                                const SizedBox(height: 22),
                                Text('ABOUT THIS HAT', style: _eyebrow),
                                const SizedBox(height: 8),
                                Text(
                                  _product.description,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 14,
                                    height: 1.55,
                                    color: AppColors.espresso
                                        .withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _buildBuyBar(),
          ],
        ),
      ),
    );
  }

  TextStyle get _eyebrow => GoogleFonts.montserrat(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.6,
        color: AppColors.turquoise,
      );

  Widget _buildGallery(List<String> images) {
    if (images.isEmpty) {
      return AspectRatio(
        aspectRatio: 1.1,
        child: Container(
          color: Colors.white,
          child: Icon(
            Icons.image_not_supported_outlined,
            size: 48,
            color: AppColors.espresso.withValues(alpha: 0.2),
          ),
        ),
      );
    }
    return Column(
      children: [
        AspectRatio(
          aspectRatio: 1.1,
          child: Container(
            color: Colors.white,
            child: PageView.builder(
              controller: _gallery,
              itemCount: images.length,
              onPageChanged: (i) => setState(() => _photo = i),
              itemBuilder: (context, i) => Semantics(
                image: true,
                label: '${_product.title}, photo ${i + 1} of ${images.length}',
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Image.network(
                    images[i],
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) =>
                        progress == null
                            ? child
                            : const Center(
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.turquoise,
                                  ),
                                ),
                              ),
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.espresso.withValues(alpha: 0.25),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (images.length > 1)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < images.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _photo ? 16 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _photo
                          ? AppColors.turquoise
                          : AppColors.espresso.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildGoodFitPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.turquoise.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_rounded, size: 14, color: AppColors.turquoise),
          const SizedBox(width: 4),
          Text(
            'Good for ${_shape?.shortLabel ?? 'your fit'}',
            style: GoogleFonts.montserrat(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.turquoise,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionGroup({
    required String label,
    required String? selected,
    required List<String> values,
    required bool Function(String) available,
    required ValueChanged<String> onSelected,
    bool Function(String)? highlight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          selected == null ? label : '$label: $selected',
          style: _eyebrow,
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in values)
              _OptionChip(
                label: value,
                selected: value == selected,
                available: available(value),
                highlighted: highlight?.call(value) ?? false,
                onTap: () => onSelected(value),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildSpecs() {
    final specs = _product.specs;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var i = 0; i < specs.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 108,
                    child: Text(
                      specs[i].$1,
                      style: GoogleFonts.montserrat(
                        fontSize: 13,
                        color: AppColors.espresso.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      specs[i].$2,
                      style: GoogleFonts.montserrat(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.espresso,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBuyBar() {
    final soldOut = !_selectionAvailable;
    final label = soldOut
        ? 'SOLD OUT IN THIS OPTION'
        : _needsSize
            ? 'CHOOSE A SIZE'
            : 'BUY AT MOON RIDGE';
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: soldOut || _needsSize ? null : _buy,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.espresso,
                foregroundColor: Colors.white,
                disabledBackgroundColor:
                    AppColors.espresso.withValues(alpha: 0.18),
                disabledForegroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              child: Text(
                label,
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.4,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.label,
    required this.selected,
    required this.available,
    required this.highlighted,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool available;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? AppColors.espresso
        : highlighted && available
            ? AppColors.turquoise
            : AppColors.border;
    return Semantics(
      button: true,
      selected: selected,
      enabled: available,
      label: available ? label : '$label, sold out',
      child: Material(
        color: selected ? AppColors.espresso : Colors.white,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: available ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: borderColor,
                width: highlighted && !selected ? 1.6 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    decoration: available ? null : TextDecoration.lineThrough,
                    color: selected
                        ? Colors.white
                        : available
                            ? AppColors.espresso
                            : AppColors.espresso.withValues(alpha: 0.35),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
