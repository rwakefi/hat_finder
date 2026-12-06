import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config/app_breakpoints.dart';
import '../services/shopify_service.dart';
import '../models/hat.dart';
import '../models/hat_size.dart';
import '../models/product_view.dart';
import '../widgets/favorite_button.dart';
import 'product_detail_screen.dart';
import '../models/head_measurement_profile.dart';
import '../models/head_shape_profile.dart';
import '../theme/moon_ridge_logo_sizes.dart';
import '../theme/wizard_header_spacing.dart';
import '../widgets/fine_tuning_tray.dart';
import '../widgets/shell_tab_bar_footer.dart';
import '../widgets/web_content_scope.dart';
import '../theme/app_colors.dart';

class HatResultsScreen extends StatefulWidget {
  final HeadShapeProfile? headShapeProfile;
  final HeadMeasurementProfile? headMeasurementProfile;
  final String? hatType;
  final String? westernStyle;
  final String? crownShape;
  final List<double>? crownHeights;
  final String? brimShape;
  final List<String>? brimWidths;

  /// Instant results from the wizard cache (full catalog loaded in background).
  final List<dynamic>? preloadedHats;
  final bool showingClosestMatches;

  /// True when the brim step was skipped because no brim shapes matched.
  final bool noBrimResults;
  final List<HatShapeInfo>? crownShapeOptions;
  final List<HatShapeInfo>? brimShapeOptions;
  final bool hideFooter;

  const HatResultsScreen({
    super.key,
    this.headShapeProfile,
    this.headMeasurementProfile,
    this.hatType,
    this.westernStyle,
    this.crownShape,
    this.crownHeights,
    this.brimShape,
    this.brimWidths,
    this.preloadedHats,
    this.showingClosestMatches = false,
    this.noBrimResults = false,
    this.crownShapeOptions,
    this.brimShapeOptions,
    this.hideFooter = false,
  });

  @override
  State<HatResultsScreen> createState() => _HatResultsScreenState();
}

class _HatResultsScreenState extends State<HatResultsScreen> {
  String? _selectedColor;
  String? _selectedVariantSize;

  /// Size chip that means "anything in stock that fits me": the numeric
  /// size, the matching letter size, or one-size hats.
  static const _mySizeToken = '__my_size__';
  late final HatSizeEstimate? _mySize =
      widget.headMeasurementProfile?.sizeEstimate;
  bool _hasMySizeMatch = false;
  bool _appliedMySizeDefault = false;

  List<String> get _sizeOptions => [
        if (_mySize != null && _hasMySizeMatch) _mySizeToken,
        ..._resultSizes,
      ];

  String _sizeChipLabel(String size) =>
      size == _mySizeToken ? 'My size ${_mySize?.usSize ?? ''}' : size;

  bool _suitsFitProfile(dynamic hat) {
    final profile = widget.headShapeProfile;
    if (profile == null) return false;
    return profile.favorsCrown(
      ShopifyService.parseMetafieldValue(hat['crownShape']),
    );
  }

  /// Hats whose crown suits the saved head shape move to the front; the
  /// existing order is kept inside each group.
  List<dynamic> _rankForFit(List<dynamic> hats) {
    if (widget.headShapeProfile == null) return hats;
    return [
      ...hats.where(_suitsFitProfile),
      ...hats.where((hat) => !_suitsFitProfile(hat)),
    ];
  }

  String? _selectedBrand;
  List<String> _resultBrands = [];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  _ResultSort _sort = _ResultSort.recommended;
  _PriceBand _priceBand = _PriceBand.any;
  final Map<String, ProductView> _viewCache = {};

  ProductView _view(dynamic hat) {
    final id = hat['id']?.toString() ?? identityHashCode(hat).toString();
    final cached = _viewCache[id];
    if (cached != null && identical(cached.raw, hat)) return cached;
    return _viewCache[id] = ProductView(hat);
  }

  Map<String, List<({String color, String variantGid, String? imageUrl})>>
      _swatchCache = {};
  List<dynamic>? _fullCatalog;
  List<dynamic> _exactHats = [];
  List<dynamic> _closestHats = [];
  List<String> _resultSizes = [];
  List<String> _resultColors = [];
  List<double>? _cachedCrownHeightOptions;
  bool _resultsLoading = true;
  Object? _resultsError;
  bool _fineTuningExpanded = false;
  bool _summaryFiltersExpanded = false;
  late String? _filterHatType;
  late String? _filterWesternStyle;
  late String? _filterCrownShape;
  late String? _filterBrimShape;
  late List<double> _filterCrownHeights;
  late List<String> _filterBrimWidths;

  static const _westernStyleOptions = ['Western', 'City', 'Outdoor'];
  bool _showingClosestMatches = false;

  // Scroll indicator
  final ScrollController _resultsScrollController = ScrollController();
  bool _canScrollDown = false;

  // Brand colors — consistent with the rest of the app & moonridgecompany.com
  static const Color _espresso = AppColors.espresso;
  static const Color _turquoise = AppColors.turquoise;
  static const Color _white = Colors.white;
  static const Color _offWhite = Color(0xFFF8F7F5);
  static const Color _borderGrey = AppColors.borderCool;

  @override
  void initState() {
    super.initState();
    _resultsScrollController.addListener(_onResultsScroll);
    _filterHatType = widget.hatType;
    _filterWesternStyle = widget.westernStyle;
    _filterCrownShape = widget.crownShape;
    _filterBrimShape = widget.brimShape;
    _filterCrownHeights = List<double>.from(widget.crownHeights ?? []);
    _filterBrimWidths = List<String>.from(widget.brimWidths ?? []);
    _showingClosestMatches = widget.showingClosestMatches;

    _loadInitialResults().then((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onResultsScroll());
    });
  }

  Future<void> _loadInitialResults() async {
    try {
      var catalog = ShopifyService.peekFullProducts();
      if (widget.preloadedHats != null) {
        catalog ??= await ShopifyService.fetchFullProducts();
        if (!mounted) return;
        setState(() {
          _fullCatalog = catalog;
          final result = _splitPreloadedHats(widget.preloadedHats!, catalog!);
          _showingClosestMatches = widget.showingClosestMatches;
          _syncResultHats(exact: result.exact, closest: result.closest);
          _cachedCrownHeightOptions = _computeCrownHeightOptions();
          _resultsLoading = false;
        });
        return;
      }

      catalog ??= await ShopifyService.fetchFullProducts();
      if (!mounted) return;
      setState(() {
        _fullCatalog = catalog;
        final result = _filterCatalog(catalog!);
        _showingClosestMatches = result.showingClosestMatchesOnly;
        _syncResultHats(exact: result.exact, closest: result.closest);
        _cachedCrownHeightOptions = _computeCrownHeightOptions();
        _resultsLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resultsError = e;
        _resultsLoading = false;
      });
    }
  }

  ({List<dynamic> exact, List<dynamic> closest}) _splitPreloadedHats(
      List<dynamic> preloaded, List<dynamic> catalog) {
    if (widget.showingClosestMatches) {
      return (exact: [], closest: preloaded);
    }
    final exact = preloaded;
    List<dynamic> closest = [];
    if (_hasActiveMainFilters) {
      final exactIds = exact.map((e) => e['id'] as String).toSet();
      final closestRaw = ShopifyService.closestMatchProducts(
        catalog,
        minimum: 250,
        hatType: _filterHatType,
        westernStyle: _showsWesternStyleFilter ? _filterWesternStyle : null,
        crownShape: _filterCrownShape,
        crownHeights: _filterCrownHeights.isEmpty ? null : _filterCrownHeights,
        brimShape: _filterBrimShape,
        brimWidths: _filterBrimWidths.isEmpty ? null : _filterBrimWidths,
      );
      closest =
          closestRaw.where((p) => !exactIds.contains(p['id'])).take(4).toList();
    }
    return (exact: exact, closest: closest);
  }

  void _syncResultHats({
    required List<dynamic> exact,
    required List<dynamic> closest,
  }) {
    // Ballcap/Beanie: best-seller tag first, then inventory.
    if (_isBallcapType) {
      _exactHats = ShopifyService.orderBallcapResults(exact);
      _closestHats = ShopifyService.orderBallcapResults(closest);
    } else {
      _exactHats = _rankForFit(exact);
      _closestHats = _rankForFit(closest);
    }
    final allHats = [..._exactHats, ..._closestHats];
    _rebuildSwatchCache(allHats);
    final sizes = <String>{};
    final colors = <String>{};
    final brands = <String>{};
    for (final hat in allHats) {
      sizes.addAll(_availableSizesForHat(hat));
      for (final entry in _swatchColorsFor(hat)) {
        colors.add(entry.color);
      }
      final vendor = ShopifyService.vendorOf(hat);
      if (vendor.isNotEmpty) brands.add(vendor);
    }
    _resultSizes = sizes.toList()..sort(ShopifyService.compareHatSizes);
    final mySize = _mySize;
    _hasMySizeMatch = mySize != null &&
        allHats.any((hat) => _hatMatchesSelectedSize(hat, _mySizeToken));
    if (!_appliedMySizeDefault && _hasMySizeMatch) {
      // First load: open on hats that are in stock in the person's size.
      _selectedVariantSize = _mySizeToken;
    }
    _appliedMySizeDefault = true;
    if (_selectedVariantSize == _mySizeToken && !_hasMySizeMatch) {
      _selectedVariantSize = null;
    }
    _resultColors = colors.toList()..sort();
    _resultBrands = brands.toList()..sort();
  }

  List<dynamic> _applySizeAndColorFilters(List<dynamic> hats) {
    var filtered = hats;
    if (_selectedVariantSize != null) {
      filtered = filtered
          .where((hat) => _hatMatchesSelectedSize(hat, _selectedVariantSize!))
          .toList();
    }
    if (_selectedColor != null) {
      filtered = filtered
          .where(
            (hat) => _swatchColorsFor(hat).any(
              (entry) =>
                  entry.color.toLowerCase() == _selectedColor!.toLowerCase(),
            ),
          )
          .toList();
    }
    if (_selectedBrand != null) {
      filtered = filtered
          .where((hat) => ShopifyService.vendorOf(hat) == _selectedBrand)
          .toList();
    }
    final terms = _searchQuery
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (terms.isNotEmpty) {
      filtered = filtered
          .where((hat) => terms.every(_view(hat).searchText.contains))
          .toList();
    }
    if (_priceBand != _PriceBand.any) {
      filtered = filtered
          .where((hat) => _priceBand.contains(_view(hat).minPrice))
          .toList();
    }
    return _sorted(filtered);
  }

  /// Applies the chosen sort. "Recommended" keeps the incoming order: fit
  /// first, then stock.
  List<dynamic> _sorted(List<dynamic> hats) {
    if (_sort == _ResultSort.recommended) return hats;
    final list = List<dynamic>.from(hats);
    int byPrice(dynamic a, dynamic b) => (_view(a).minPrice ?? double.infinity)
        .compareTo(_view(b).minPrice ?? double.infinity);
    switch (_sort) {
      case _ResultSort.priceLow:
        list.sort(byPrice);
      case _ResultSort.priceHigh:
        list.sort(
          (a, b) =>
              (_view(b).minPrice ?? -1).compareTo(_view(a).minPrice ?? -1),
        );
      case _ResultSort.newest:
        final epoch = DateTime.fromMillisecondsSinceEpoch(0);
        list.sort(
          (a, b) => (_view(b).createdAt ?? epoch)
              .compareTo(_view(a).createdAt ?? epoch),
        );
      case _ResultSort.bestSellers:
        list.sort(ShopifyService.comparePickerExampleProducts);
      case _ResultSort.recommended:
        break;
    }
    return list;
  }

  bool get _hasToolbarFilters =>
      _searchQuery.trim().isNotEmpty || _priceBand != _PriceBand.any;

  List<dynamic> get _displayExactHats => _applySizeAndColorFilters(_exactHats);
  List<dynamic> get _displayClosestHats =>
      _applySizeAndColorFilters(_closestHats);

  List<double> _computeCrownHeightOptions() {
    final baseline = defaultCrownHeightOptions();
    final catalog = _fullCatalog;
    if (catalog == null) return baseline;
    final fromCatalog = ShopifyService.uniqueCrownHeights(catalog);
    if (fromCatalog.isEmpty) return baseline;
    return {...baseline, ...fromCatalog}.toList()..sort();
  }

  List<double> _crownHeightOptionsForFineTuning() {
    return _cachedCrownHeightOptions ?? _computeCrownHeightOptions();
  }

  bool get _showsWesternStyleFilter {
    final type = (_filterHatType ?? widget.hatType ?? '').toLowerCase();
    if (type.contains('ballcap') ||
        type.contains('beanie') ||
        type.contains('flat cap')) {
      return false;
    }
    return true;
  }

  bool get _showsFineTuningTray {
    final type = (_filterHatType ?? widget.hatType ?? '').toLowerCase();
    return !type.contains('ballcap') &&
        !type.contains('beanie') &&
        !type.contains('flat cap');
  }

  /// Card aspect ratio (width / height).  Lower = taller cards, which gives the
  /// text section enough room for title + price + 4 attribute rows + CTA.
  double _resultsCardAspectRatio(BuildContext context) {
    if (AppBreakpoints.isDesktop(context)) return 0.76;
    if (AppBreakpoints.isLaptop(context)) return 0.70;
    final size = MediaQuery.sizeOf(context);
    final height = size.height;
    // Wide phones have room to spare under the specs at the default ratio.
    if (size.width >= 420 && size.width < 600) return 0.49;
    if (height < 700) return 0.43;
    if (height < 820) return 0.44;
    return 0.45;
  }

  int _resultsCrossAxisCount(BuildContext context) =>
      AppBreakpoints.gridCrossAxisCount(context, laptop: 3, desktop: 4);

  bool get _isBallcapType {
    final type = (_filterHatType ?? widget.hatType ?? '').toLowerCase();
    return type.contains('ballcap') ||
        type.contains('ball cap') ||
        type.contains('beanie') ||
        type.contains('flat cap');
  }

  bool get _hasActiveMainFilters =>
      _filterHatType != null ||
      _filterWesternStyle != null ||
      _filterCrownShape != null ||
      _filterBrimShape != null ||
      _filterCrownHeights.isNotEmpty ||
      _filterBrimWidths.isNotEmpty;

  ({List<dynamic> exact, List<dynamic> closest, bool showingClosestMatchesOnly})
      _filterCatalog(List<dynamic> catalog) {
    final filterArgs = (
      hatType: _filterHatType,
      westernStyle: _showsWesternStyleFilter ? _filterWesternStyle : null,
      crownShape: _filterCrownShape,
      crownHeights: _filterCrownHeights.isEmpty ? null : _filterCrownHeights,
      brimShape: _filterBrimShape,
      brimWidths: _filterBrimWidths.isEmpty ? null : _filterBrimWidths,
    );

    final exact = ShopifyService.filterProducts(
      catalog,
      hatType: filterArgs.hatType,
      westernStyle: filterArgs.westernStyle,
      crownShape: filterArgs.crownShape,
      crownHeights: filterArgs.crownHeights,
      brimShape: filterArgs.brimShape,
      brimWidths: filterArgs.brimWidths,
    );

    List<dynamic> closest = [];
    bool showingClosestMatchesOnly = false;

    if (exact.isEmpty) {
      showingClosestMatchesOnly = true;
      closest = ShopifyService.closestMatchProducts(
        catalog,
        minimum: 4,
        hatType: filterArgs.hatType,
        westernStyle: filterArgs.westernStyle,
        crownShape: filterArgs.crownShape,
        crownHeights: filterArgs.crownHeights,
        brimShape: filterArgs.brimShape,
        brimWidths: filterArgs.brimWidths,
      );
    } else {
      if (_hasActiveMainFilters) {
        final exactIds = exact.map((e) => e['id'] as String).toSet();
        final closestRaw = ShopifyService.closestMatchProducts(
          catalog,
          minimum: 250,
          hatType: filterArgs.hatType,
          westernStyle: filterArgs.westernStyle,
          crownShape: filterArgs.crownShape,
          crownHeights: filterArgs.crownHeights,
          brimShape: filterArgs.brimShape,
          brimWidths: filterArgs.brimWidths,
        );
        closest = closestRaw
            .where((p) => !exactIds.contains(p['id']))
            .take(4)
            .toList();
      }
    }

    return (
      exact: ShopifyService.orderResultsCatalog(exact),
      closest: ShopifyService.orderResultsCatalog(closest),
      showingClosestMatchesOnly: showingClosestMatchesOnly,
    );
  }

  void _applyFilters() {
    final source = _fullCatalog;
    if (source == null) return;
    setState(() {
      final keepMySize = _selectedVariantSize == _mySizeToken;
      _selectedColor = null;
      _selectedVariantSize = keepMySize ? _mySizeToken : null;
      _selectedBrand = null;
      final result = _filterCatalog(source);
      _showingClosestMatches = result.showingClosestMatchesOnly;
      _syncResultHats(exact: result.exact, closest: result.closest);
    });
  }

  bool get _hasActiveFilters =>
      _filterHatType != null ||
      _filterWesternStyle != null ||
      _filterCrownShape != null ||
      _filterBrimShape != null ||
      _filterCrownHeights.isNotEmpty ||
      _filterBrimWidths.isNotEmpty ||
      _selectedColor != null ||
      _selectedVariantSize != null ||
      _selectedBrand != null ||
      _hasToolbarFilters;

  void _clearAllFilters() {
    if (!_hasActiveFilters) return;
    setState(() {
      _filterHatType = null;
      _filterWesternStyle = null;
      _filterCrownShape = null;
      _filterBrimShape = null;
      _filterCrownHeights = [];
      _filterBrimWidths = [];
      _selectedColor = null;
      _selectedVariantSize = null;
      _selectedBrand = null;
      _fineTuningExpanded = false;
      _searchController.clear();
      _searchQuery = '';
      _priceBand = _PriceBand.any;
    });
    _applyFilters();
  }

  void _onFineTuningChanged(FineTuningValues values) {
    _filterCrownHeights = List<double>.from(values.crownHeights);
    _filterBrimWidths = List<String>.from(values.brimWidths);
    _applyFilters();
  }

  Future<void> _pickHatType() async {
    final picked = await showShapeFilterSheet(
      context,
      title: 'Hat type',
      current: _filterHatType,
      options: hatTypes,
    );
    if (!mounted || picked == _filterHatType) return;
    _filterHatType = picked;
    if (!_showsWesternStyleFilter) _filterWesternStyle = null;
    _applyFilters();
  }

  Future<void> _pickWesternStyle() async {
    final picked = await showStringFilterSheet(
      context,
      title: 'Hat Style',
      current: _filterWesternStyle,
      options: _westernStyleOptions,
    );
    if (!mounted || picked == _filterWesternStyle) return;
    _filterWesternStyle = picked;
    _applyFilters();
  }

  Future<void> _pickCrownShape() async {
    final picked = await showShapeFilterSheet(
      context,
      title: 'Crown shape',
      current: _filterCrownShape,
      options: widget.crownShapeOptions ?? crownShapes,
    );
    if (!mounted || picked == _filterCrownShape) return;
    _filterCrownShape = picked;
    _applyFilters();
  }

  Future<void> _pickBrimShape() async {
    final picked = await showShapeFilterSheet(
      context,
      title: 'Brim shape',
      current: _filterBrimShape,
      options: widget.brimShapeOptions ?? brimShapes,
    );
    if (!mounted || picked == _filterBrimShape) return;
    _filterBrimShape = picked;
    _applyFilters();
  }

  String _crownSummaryLabel() {
    return _filterCrownShape ?? 'Any';
  }

  String _brimSummaryLabel() {
    return _filterBrimShape ?? 'Any';
  }

  String _metaValue(dynamic entry) {
    final value = ShopifyService.parseMetafieldValue(entry);
    return value.isEmpty ? '—' : value;
  }

  String _formatInchesDisplay(dynamic entry) {
    final raw = _metaValue(entry);
    if (raw == '—') return raw;
    if (raw.toLowerCase().contains('inch')) return raw;
    final parsed = double.tryParse(raw);
    if (parsed != null) return formatMeasurement(parsed);
    return raw;
  }

  String? _variantOptionValue(
    dynamic node, {
    required String optionName,
  }) {
    for (final opt in (node['selectedOptions'] as List<dynamic>? ?? [])) {
      if (opt['name'].toString().toLowerCase() == optionName.toLowerCase()) {
        final value = opt['value'].toString().trim();
        return value.isEmpty ? null : value;
      }
    }
    return null;
  }

  List<String> _availableSizesForHat(dynamic hat) {
    final sizes = <String>{};
    for (final edge in (hat['variants']?['edges'] as List<dynamic>? ?? [])) {
      final node = edge['node'];
      if (node == null || !_variantIsAvailable(node)) continue;
      final size = _variantOptionValue(node, optionName: 'size');
      if (size != null && ShopifyService.isHatHeadSize(size)) {
        sizes.add(size);
      }
    }
    return sizes.toList();
  }

  bool _hatMatchesSelectedSize(dynamic hat, String selectedSize) {
    for (final edge in (hat['variants']?['edges'] as List<dynamic>? ?? [])) {
      final node = edge['node'];
      if (node == null || !_variantIsAvailable(node)) continue;
      final size = _variantOptionValue(node, optionName: 'size');
      if (size == null) continue;
      if (selectedSize == _mySizeToken) {
        if (_mySize?.matchesSizeLabel(size) ?? false) return true;
        continue;
      }
      if (size.toLowerCase() == selectedSize.toLowerCase()) {
        return true;
      }
    }
    return false;
  }

  Widget _buildChipFilterBar<T>({
    required IconData icon,
    required String label,
    required List<T> options,
    required T? selected,
    required String Function(T) labelFor,
    required ValueChanged<T?> onSelected,
    bool compact = false,
  }) {
    final chipHeight = compact ? 28.0 : 34.0;
    final chipPaddingH = compact ? 10.0 : 14.0;
    final chipPaddingV = compact ? 5.0 : 7.0;
    final chipFontSize = compact ? 10.0 : 11.0;
    final labelFontSize = compact ? 10.0 : 11.0;
    final iconSize = compact ? 14.0 : 16.0;

    return Container(
      color: _white,
      padding: EdgeInsets.fromLTRB(12, compact ? 4 : 8, 12, compact ? 4 : 8),
      child: Row(
        children: [
          Icon(icon, size: iconSize, color: _espresso.withValues(alpha: 0.4)),
          const SizedBox(width: 8),
          Text(
            label,
            style: GoogleFonts.montserrat(
              fontSize: labelFontSize,
              fontWeight: FontWeight.w700,
              color: _turquoise,
              letterSpacing: compact ? 1.4 : 2.0,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: chipHeight,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => onSelected(null),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: chipPaddingH,
                          vertical: chipPaddingV,
                        ),
                        decoration: BoxDecoration(
                          color: selected == null ? _turquoise : _white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected == null ? _turquoise : _borderGrey,
                          ),
                        ),
                        child: Text(
                          'All',
                          style: GoogleFonts.montserrat(
                            fontSize: chipFontSize,
                            fontWeight: FontWeight.w600,
                            color: selected == null ? _white : _espresso,
                          ),
                        ),
                      ),
                    ),
                  ),
                  ...options.map((option) {
                    final isSelected = selected == option;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: GestureDetector(
                        onTap: () => onSelected(option),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: chipPaddingH,
                            vertical: chipPaddingV,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected ? _turquoise : _white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? _turquoise : _borderGrey,
                            ),
                          ),
                          child: Text(
                            labelFor(option),
                            style: GoogleFonts.montserrat(
                              fontSize: chipFontSize,
                              fontWeight: FontWeight.w600,
                              color: isSelected ? _white : _espresso,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _rebuildSwatchCache(List<dynamic> hats) {
    _swatchCache = {
      for (final hat in hats) (hat['id'] as String): _computeSwatchColors(hat),
    };
  }

  List<({String color, String variantGid, String? imageUrl})> _swatchColorsFor(
      dynamic hat) {
    final id = hat['id'] as String?;
    if (id != null && _swatchCache.containsKey(id)) {
      return _swatchCache[id]!;
    }
    return _computeSwatchColors(hat);
  }

  bool _isFeltHat(dynamic hat) {
    final material = _metaValue(hat['feltStrawOrBallcap']).toLowerCase();
    return material.contains('felt');
  }

  bool _isStrawHat(dynamic hat) {
    final material = _metaValue(hat['feltStrawOrBallcap']).toLowerCase();
    return material.contains('straw');
  }

  /// Felt hats only; straw and ballcaps never show color swatches.
  bool _shouldShowColorSwatches(dynamic hat) =>
      _isFeltHat(hat) && !_isStrawHat(hat);

  bool _variantIsAvailable(dynamic node) {
    if (node['availableForSale'] == true) return true;
    final qty = (node['inventoryQuantity'] as num?)?.toInt();
    if (qty == null) return false;
    return qty > 0 || qty == -1;
  }

  /// In-stock felt colors with a variant id for deep-linking (includes single-color felt).
  List<({String color, String variantGid, String? imageUrl})>
      _computeSwatchColors(dynamic hat) {
    if (!_shouldShowColorSwatches(hat)) return [];

    final variants = hat['variants']?['edges'] as List<dynamic>? ?? [];
    final availableByColor = <String, bool>{};
    final variantByColor = <String, String>{};
    final imageByColor = <String, String?>{};

    for (final edge in variants) {
      final node = edge['node'];
      if (node == null) continue;
      String? colorName;
      for (final opt in (node['selectedOptions'] as List<dynamic>? ?? [])) {
        if (opt['name'].toString().toLowerCase() == 'color') {
          colorName = opt['value'].toString();
          break;
        }
      }
      if (colorName == null || colorName.isEmpty) continue;
      if (_variantIsAvailable(node)) {
        availableByColor[colorName] = true;
        variantByColor.putIfAbsent(colorName, () => node['id'] as String);
        final imageUrl = node['image']?['url'] as String?;
        if (imageUrl != null &&
            imageUrl.isNotEmpty &&
            (imageByColor[colorName] == null ||
                imageByColor[colorName]!.isEmpty)) {
          imageByColor[colorName] = imageUrl;
        } else {
          imageByColor.putIfAbsent(colorName, () => null);
        }
      }
    }

    for (final colorName in availableByColor.keys) {
      if (imageByColor[colorName] != null &&
          imageByColor[colorName]!.isNotEmpty) {
        continue;
      }
      final matched = _findProductImageForColor(hat, colorName);
      if (matched != null) {
        imageByColor[colorName] = matched;
      }
    }

    var colors = availableByColor.keys
        .map(
          (c) => (
            color: c,
            variantGid: variantByColor[c]!,
            imageUrl: imageByColor[c],
          ),
        )
        .toList()
      ..sort((a, b) => a.color.compareTo(b.color));

    if (colors.isNotEmpty) return colors;

    // Metafield color when there is no Color option (uncommon on felt).
    final colorMeta = _metaValue(hat['color']);
    if (colorMeta != '—' && colorMeta.isNotEmpty) {
      for (final edge in variants) {
        final node = edge['node'];
        if (node != null && _variantIsAvailable(node) && node['id'] != null) {
          final imageUrl = (node['image']?['url'] as String?) ??
              _findProductImageForColor(hat, colorMeta);
          return [
            (
              color: colorMeta,
              variantGid: node['id'] as String,
              imageUrl: imageUrl,
            ),
          ];
        }
      }
    }

    return [];
  }

  void _onResultsScroll() {
    if (!_resultsScrollController.hasClients) return;
    final pos = _resultsScrollController.position;
    final canScroll =
        pos.maxScrollExtent > 0 && pos.pixels < pos.maxScrollExtent - 24;
    if (canScroll != _canScrollDown) {
      setState(() => _canScrollDown = canScroll);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _resultsScrollController.removeListener(_onResultsScroll);
    _resultsScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _offWhite,
      appBar: AppBar(
        backgroundColor: _offWhite,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: AppBreakpoints.useWebTopNavigation(context)
            ? 40
            : MoonRidgeLogoSizes.resultsToolbar,
        leading: Semantics(
          label: 'Back',
          button: true,
          child: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_ios_new,
                color: _espresso, size: 20),
            onPressed: () {
              if (Navigator.canPop(context)) {
                Navigator.pop(context);
              }
            },
          ),
        ),
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!AppBreakpoints.useWebTopNavigation(context)) ...[
              Image.asset(
                'assets/images/Moon Ridge Header Logo.png',
                height: MoonRidgeLogoSizes.results,
              ),
              const SizedBox(height: WizardHeaderSpacing.gap),
            ],
            Text(
              'YOUR MATCHES',
              style: GoogleFonts.montserrat(
                fontSize: 13,
                color: _espresso,
                letterSpacing: 2.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        centerTitle: true,
      ),
      body: ShellNavigationHost(
        selectedIndex: 1,
        showNavigation: !widget.hideFooter,
        child: WebContentScope(
          child: Column(
            children: [
              // Turquoise progress accent line
              Container(height: 3, color: _turquoise),
              const SizedBox(height: WizardHeaderSpacing.gap),
              _buildSearchSummary(),
              if (_showingClosestMatches) _buildClosestMatchesBanner(),
              const Divider(height: 1, color: _borderGrey),
              Expanded(
                child: _buildResultsBody(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultsBody() {
    if (_resultsLoading) {
      return Semantics(
        label: 'Finding your perfect hat',
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: _resultsCrossAxisCount(context),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: _resultsCardAspectRatio(context),
          ),
          itemCount: _resultsCrossAxisCount(context) * 2,
          itemBuilder: (_, __) => const _SkeletonHatCard(),
        ),
      );
    }
    if (_resultsError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.wifi_off_rounded,
                size: 56,
                color: _espresso.withValues(alpha: 0.2),
              ),
              const SizedBox(height: 20),
              Text(
                'Couldn\'t load hats',
                style: GoogleFonts.montserrat(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _espresso,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Check your connection and try again.',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  color: _espresso.withValues(alpha: 0.55),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton.icon(
                onPressed: () {
                  setState(() {
                    _resultsError = null;
                    _resultsLoading = true;
                  });
                  _loadInitialResults();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(
                  'TRY AGAIN',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: _turquoise,
                  foregroundColor: _white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () {
                  if (Navigator.canPop(context)) Navigator.pop(context);
                },
                child: Text(
                  'Go back',
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _espresso.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_exactHats.isEmpty && _closestHats.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off_rounded,
                  size: 56, color: _espresso.withValues(alpha: 0.2)),
              const SizedBox(height: 20),
              Text(
                'Nothing matches these filters',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _espresso,
                  letterSpacing: 1.0,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Loosen up your shape or size choices and we\'ll find something.',
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 14,
                  color: _espresso.withValues(alpha: 0.5),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: _clearAllFilters,
                style: FilledButton.styleFrom(
                  backgroundColor: _turquoise,
                  foregroundColor: _white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: Text(
                  'CLEAR ALL FILTERS',
                  style: GoogleFonts.montserrat(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final displayExact = _displayExactHats;
    final displayClosest = _displayClosestHats;

    final crossAxisCount = _resultsCrossAxisCount(context);
    final emptySlots =
        (crossAxisCount - (displayExact.length % crossAxisCount)) %
            crossAxisCount;
    final showScrollPrompt = emptySlots > 0 && displayClosest.isNotEmpty;
    final exactGridItemCount = displayExact.length + (showScrollPrompt ? 1 : 0);

    final compactChips = !AppBreakpoints.isDesktop(context);
    return Column(
      children: [
        _buildSearchSortBar(),
        if (_resultSizes.isNotEmpty)
          _buildChipFilterBar<String>(
            icon: Icons.straighten_outlined,
            label: 'SIZE',
            options: _sizeOptions,
            selected: _selectedVariantSize,
            labelFor: _sizeChipLabel,
            onSelected: (size) => setState(() => _selectedVariantSize = size),
            compact: compactChips,
          ),
        if (_resultSizes.isNotEmpty && !compactChips)
          const Divider(height: 1, color: _borderGrey),
        if (_resultColors.isNotEmpty)
          _buildChipFilterBar<String>(
            icon: Icons.palette_outlined,
            label: 'COLOR',
            options: _resultColors,
            selected: _selectedColor,
            labelFor: (color) => color,
            onSelected: (color) => setState(() => _selectedColor = color),
            compact: compactChips,
          ),
        if (_resultColors.isNotEmpty)
          const Divider(height: 1, color: _borderGrey),
        // Brand filter — only shown for Ballcap/Beanie when 2+ brands present.
        if (_isBallcapType && _resultBrands.length > 1) ...[
          _buildChipFilterBar<String>(
            icon: Icons.storefront_outlined,
            label: 'BRAND',
            options: _resultBrands,
            selected: _selectedBrand,
            labelFor: (brand) => brand,
            onSelected: (brand) => setState(() => _selectedBrand = brand),
            compact: compactChips,
          ),
          const Divider(height: 1, color: _borderGrey),
        ],
        Expanded(
          child: (displayExact.isEmpty && displayClosest.isEmpty)
              ? _buildChipFilteredEmptyState()
              : Stack(
                  children: [
                    CustomScrollView(
                      controller: _resultsScrollController,
                      slivers: [
                        if (displayExact.isNotEmpty)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              12,
                              12,
                              12,
                              displayClosest.isNotEmpty ? 12 : 80,
                            ),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: _resultsCrossAxisCount(context),
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio:
                                    _resultsCardAspectRatio(context),
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  if (index < displayExact.length) {
                                    return RepaintBoundary(
                                      child: _buildHatCard(displayExact[index]),
                                    );
                                  } else {
                                    return RepaintBoundary(
                                      child: _buildScrollPromptCard(),
                                    );
                                  }
                                },
                                childCount: exactGridItemCount,
                                addAutomaticKeepAlives: false,
                                addRepaintBoundaries: true,
                              ),
                            ),
                          ),
                        if (displayExact.isNotEmpty &&
                            displayClosest.isNotEmpty)
                          SliverToBoxAdapter(
                            child: _buildClosestMatchesHeader(),
                          ),
                        if (displayClosest.isNotEmpty)
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(
                              12,
                              displayExact.isNotEmpty ? 12 : 12,
                              12,
                              80,
                            ),
                            sliver: SliverGrid(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: _resultsCrossAxisCount(context),
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio:
                                    _resultsCardAspectRatio(context),
                              ),
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  return RepaintBoundary(
                                    child: _buildHatCard(
                                      displayClosest[index],
                                      isClosestMatch: true,
                                    ),
                                  );
                                },
                                childCount: displayClosest.length,
                                addAutomaticKeepAlives: false,
                                addRepaintBoundaries: true,
                              ),
                            ),
                          ),
                      ],
                    ),
                    // Scroll-down indicator — fades in when more content is below
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                      right: 20,
                      bottom: _canScrollDown ? 28 : -60,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 300),
                        opacity: _canScrollDown ? 1.0 : 0.0,
                        child: GestureDetector(
                          onTap: () {
                            _resultsScrollController.animateTo(
                              _resultsScrollController.offset + 320,
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeOut,
                            );
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _turquoise.withValues(alpha: 0.35),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: _espresso.withValues(alpha: 0.10),
                                  blurRadius: 10,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: _turquoise,
                              size: 26,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildScrollPromptCard() {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(16),
        border:
            Border.all(color: _turquoise.withValues(alpha: 0.3), width: 1.0),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () {
            if (_resultsScrollController.hasClients) {
              _resultsScrollController.animateTo(
                _resultsScrollController.offset + 400,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          },
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _turquoise.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_downward,
                  color: _turquoise,
                  size: 32,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'MORE MATCHES',
                style: GoogleFonts.montserrat(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _turquoise,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Scroll down',
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: _espresso.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClosestMatchesHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Divider(
                  color: _borderGrey,
                  thickness: 1,
                  endIndent: 16,
                ),
              ),
              Text(
                'CLOSE MATCHES',
                style: GoogleFonts.montserrat(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _turquoise,
                  letterSpacing: 2.0,
                ),
              ),
              const Expanded(
                child: Divider(
                  color: _borderGrey,
                  thickness: 1,
                  indent: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Hats that match some of your style preferences',
            textAlign: TextAlign.center,
            style: GoogleFonts.montserrat(
              fontSize: 12,
              color: _espresso.withValues(alpha: 0.5),
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  /// Empty state when size/color chips filter ALL results to zero.
  /// Differentiates "data exists but filtered out" from "genuinely no matches."
  Widget _buildChipFilteredEmptyState() {
    final hasUnderlying = _exactHats.isNotEmpty || _closestHats.isNotEmpty;
    final isSize = _selectedVariantSize != null;
    final isColor = _selectedColor != null;
    final isBrand = _selectedBrand != null;

    String message;
    String? hint;
    String ctaLabel;
    VoidCallback onClear;

    if (hasUnderlying && _hasToolbarFilters) {
      final query = _searchQuery.trim();
      message = query.isNotEmpty
          ? 'Nothing here matches "$query".'
          : 'No hats here in that price range.';
      hint = 'Clear the search and price to see every match again.';
      ctaLabel = 'Clear search and price';
      onClear = () => setState(() {
            _searchController.clear();
            _searchQuery = '';
            _priceBand = _PriceBand.any;
          });
    } else if (hasUnderlying && isBrand) {
      message = 'No matches for brand "$_selectedBrand".';
      hint =
          'Other brands carry this style — clear the brand filter to see all.';
      ctaLabel = 'Clear brand filter';
      onClear = () => setState(() => _selectedBrand = null);
    } else if (hasUnderlying && (isSize || isColor)) {
      final what = isSize
          ? (_selectedVariantSize == _mySizeToken
              ? 'your size (${_mySize?.label ?? ''})'
              : 'size $_selectedVariantSize')
          : 'color $_selectedColor';
      message = 'No matches in $what.';
      hint = isSize
          ? 'Hats exist for your style — try a nearby size or clear the filter.'
          : 'Those hats don\'t come in this color. Clear to see all options.';
      ctaLabel = isSize ? 'Clear size filter' : 'Clear color filter';
      onClear = () => setState(() {
            if (isSize) _selectedVariantSize = null;
            if (isColor) _selectedColor = null;
          });
    } else {
      message = isBrand
          ? 'No hats from this brand.'
          : isSize
              ? 'No hats in this size.'
              : isColor
                  ? 'No hats in this color.'
                  : 'No hats match these filters.';
      hint = null;
      ctaLabel = 'Clear all filters';
      onClear = _clearAllFilters;
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.filter_alt_off_rounded,
              size: 40,
              color: _espresso.withValues(alpha: 0.18),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.montserrat(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: _espresso.withValues(alpha: 0.65),
              ),
            ),
            if (hint != null) ...[
              const SizedBox(height: 8),
              Text(
                hint,
                textAlign: TextAlign.center,
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  color: _espresso.withValues(alpha: 0.42),
                  height: 1.45,
                ),
              ),
            ],
            const SizedBox(height: 20),
            TextButton(
              onPressed: onClear,
              style: TextButton.styleFrom(
                foregroundColor: _turquoise,
              ),
              child: Text(
                ctaLabel,
                style: GoogleFonts.montserrat(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHatCard(dynamic hat, {bool isClosestMatch = false}) {
    final title = hat['title'] ?? 'Unknown Hat';

    // Metafield values
    final crownShape = _metaValue(hat['crownShape']);
    final crownHeight = _formatInchesDisplay(hat['crownHeight']);
    final material = _metaValue(hat['feltStrawOrBallcap']);
    final brimShape = _metaValue(hat['brimShape']);
    final brimWidth = _formatInchesDisplay(hat['brimWidth']);
    final hatTypeLower = (widget.hatType ?? _filterHatType ?? '').toLowerCase();
    final prodType = _metaValue(hat['feltStrawOrBallcap']).toLowerCase();
    final isBallcap = hatTypeLower.contains('ballcap') ||
        hatTypeLower.contains('beanie') ||
        hatTypeLower.contains('flat cap') ||
        prodType.contains('ballcap') ||
        prodType.contains('beanie') ||
        prodType.contains('flat cap');

    final swatchColors = _swatchColorsFor(hat);
    final cardSwatches = swatchColors.length > 1
        ? swatchColors
        : <({String color, String variantGid, String? imageUrl})>[];
    final imageUrl = _heroImageForHat(hat, swatchColors);
    final cardImageUrls = _cardImageUrls(hat, imageUrl, swatchColors);
    final imageCacheWidth = (MediaQuery.sizeOf(context).width *
            0.5 *
            MediaQuery.devicePixelRatioOf(context))
        .round();

    String priceStr = '';
    try {
      final edges = hat['variants']?['edges'] as List<dynamic>? ?? [];
      double? minPrice;
      double? maxPrice;
      for (final edge in edges) {
        final node = edge['node'];
        if (node == null || !_variantIsAvailable(node)) continue;
        final priceData = node['price'];
        double? p;
        if (priceData is String) {
          p = double.tryParse(priceData);
        } else if (priceData != null && priceData['amount'] != null) {
          p = double.tryParse(priceData['amount'].toString());
        }
        if (p == null) continue;
        if (minPrice == null || p < minPrice) minPrice = p;
        if (maxPrice == null || p > maxPrice) maxPrice = p;
      }
      if (minPrice != null) {
        final lo = '\$${minPrice.toStringAsFixed(2)}';
        final hi = maxPrice != null && (maxPrice - minPrice) > 0.005
            ? '\$${maxPrice.toStringAsFixed(2)}'
            : null;
        priceStr = hi != null ? 'From $lo' : lo;
      }
    } catch (e) {
      debugPrint('Price parse error for "$title": $e');
    }

    Future<void> openProduct({String? color}) async {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ProductDetailScreen(
            product: hat,
            initialColor: color,
          ),
        ),
      );
    }

    final cardBorderColor = isClosestMatch ? _borderGrey : _turquoise;

    return Container(
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorderColor, width: 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Hero image — GestureDetector only, so PageView swipes never
            // compete with an InkWell tap recognizer in the same arena.
            Expanded(
              flex: AppBreakpoints.isLaptop(context) ? 4 : 3,
              child: GestureDetector(
                onTap: openProduct,
                child: Container(
                  color: _white,
                  child: Stack(
                    clipBehavior: Clip.antiAlias,
                    children: [
                      Positioned.fill(
                        child: _CardImageGallery(
                          imageUrls: cardImageUrls,
                          cacheWidth: imageCacheWidth,
                        ),
                      ),
                      Positioned(
                        bottom: 6,
                        right: 6,
                        child: FavoriteButton(product: _view(hat), size: 32),
                      ),
                      if (!isBallcap && _suitsFitProfile(hat))
                        Positioned(
                          top: 8,
                          left: 8,
                          child: _buildFitBadge(),
                        ),
                      // Laptop/desktop: swatches fit in the image corner because
                      // the larger card has room.  Mobile uses a strip below.
                      if (cardSwatches.isNotEmpty &&
                          AppBreakpoints.isLaptop(context))
                        Positioned(
                          top: 6,
                          right: 10,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: cardSwatches.map((entry) {
                              return Tooltip(
                                message: entry.color,
                                preferBelow: false,
                                verticalOffset: 12,
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 8),
                                textStyle: GoogleFonts.montserrat(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _white,
                                ),
                                decoration: BoxDecoration(
                                  color: _espresso.withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Semantics(
                                  label: 'View ${entry.color} colorway',
                                  button: true,
                                  hint: 'Opens product page',
                                  child: GestureDetector(
                                    onTap: () =>
                                        openProduct(color: entry.color),
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      margin: const EdgeInsets.only(left: 5),
                                      width: 28,
                                      height: 28,
                                      alignment: Alignment.center,
                                      child: _buildColorSwatchCircle(
                                        colorName: entry.color,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                    ],
                  ),
                ),
              ), // GestureDetector
            ), // image Expanded
            // Mobile swatch strip — 28 px between image and text so dots
            // never overlap the product photo on small screens.
            if (cardSwatches.isNotEmpty && !AppBreakpoints.isLaptop(context))
              Container(
                color: _white,
                height: 28,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: cardSwatches.map((entry) {
                    return Tooltip(
                      message: entry.color,
                      preferBelow: false,
                      verticalOffset: 12,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _white,
                      ),
                      decoration: BoxDecoration(
                        color: _espresso.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Semantics(
                        label: 'View ${entry.color} colorway',
                        button: true,
                        hint: 'Opens product page',
                        child: GestureDetector(
                          onTap: () => openProduct(color: entry.color),
                          behavior: HitTestBehavior.opaque,
                          child: Container(
                            margin: const EdgeInsets.only(left: 5),
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            child: _buildColorSwatchCircle(
                              colorName: entry.color,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            // Text + button — InkWell here only, so ripple never competes
            // with the gallery PageView's horizontal drag gesture.
            Expanded(
              flex: 4,
              child: Material(
                color: _white,
                child: InkWell(
                  onTap: openProduct,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ClipRect(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: GoogleFonts.montserrat(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _espresso,
                                    letterSpacing: 0.1,
                                    height: 1.3,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                if (priceStr.isNotEmpty)
                                  Text(
                                    priceStr,
                                    style: GoogleFonts.montserrat(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: _turquoise,
                                    ),
                                  ),
                                const SizedBox(height: 6),
                                if (!isBallcap) ...[
                                  _buildAttribute(
                                      'Crown', shortShapeLabel(crownShape)),
                                  _buildAttribute('Crown Ht', crownHeight),
                                  _buildAttribute(
                                      'Brim', shortShapeLabel(brimShape)),
                                  _buildAttribute('Brim W', brimWidth),
                                ] else ...[
                                  _buildAttribute('Material', material),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                        child: FilledButton(
                          onPressed: openProduct,
                          style: FilledButton.styleFrom(
                            backgroundColor: _turquoise,
                            foregroundColor: _white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            minimumSize: const Size(double.infinity, 36),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            'VIEW HAT',
                            style: GoogleFonts.montserrat(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttribute(String label, String value) {
    // Skip rows with no real data — "—" is the sentinel for an unset metafield.
    if (value.isEmpty || value == '—') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: GoogleFonts.montserrat(
              fontSize: 10,
              color: _espresso.withValues(alpha: 0.45),
              fontWeight: FontWeight.w500,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: GoogleFonts.montserrat(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: _espresso.withValues(alpha: 0.82),
                letterSpacing: 0.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchSummary() {
    final isLaptop = AppBreakpoints.isLaptop(context);

    return Container(
      color: _offWhite,
      constraints: BoxConstraints(maxHeight: isLaptop ? 140 : 180),
      child: SingleChildScrollView(
        padding:
            EdgeInsets.fromLTRB(16, isLaptop ? 6 : 8, 16, isLaptop ? 4 : 6),
        child: Column(
          children: [
            if (widget.headShapeProfile != null) ...[
              _buildFitProfileSummary(widget.headShapeProfile!),
              SizedBox(height: isLaptop ? 4 : 8),
            ],
            if (widget.headMeasurementProfile != null) ...[
              _buildMeasurementSummary(widget.headMeasurementProfile!),
              SizedBox(height: isLaptop ? 4 : 8),
            ],
            _buildCollapsibleSummaryFilters(),
            if (_showsFineTuningTray && !isLaptop) ...[
              const SizedBox(height: 4),
              FineTuningTray(
                expanded: _fineTuningExpanded,
                onExpandedChanged: (open) =>
                    setState(() => _fineTuningExpanded = open),
                crownHeights: _filterCrownHeights,
                brimWidths: _filterBrimWidths,
                crownHeightOptions: _crownHeightOptionsForFineTuning(),
                onChanged: _onFineTuningChanged,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildClosestMatchesBanner() {
    final message = widget.noBrimResults
        ? 'No exact match on brim — here are the closest options we carry.'
        : 'No exact matches on all filters — showing the closest options we found. '
            'Adjust filters above to narrow further.';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: _turquoise.withValues(alpha: 0.12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.tune_rounded, size: 18, color: _turquoise),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: GoogleFonts.montserrat(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _espresso.withValues(alpha: 0.82),
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFitProfileSummary(HeadShapeProfile profile) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.face_retouching_natural_outlined,
          size: 18,
          color: _turquoise,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${profile.shortLabel}: crowns that tend to suit your head shape '
            'are marked Good Fit and shown first. ${profile.fitGuidance}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.montserrat(
              fontSize: 12,
              height: 1.35,
              color: _espresso.withValues(alpha: 0.72),
            ),
          ),
        ),
      ],
    );
  }

  /// Search box plus sort and price menus, one row above the chip filters.
  Widget _buildSearchSortBar() {
    return Container(
      color: _white,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 38,
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _searchQuery = value),
                style: GoogleFonts.montserrat(fontSize: 13, color: _espresso),
                decoration: InputDecoration(
                  hintText: 'Search these hats',
                  hintStyle: GoogleFonts.montserrat(
                    fontSize: 13,
                    color: _espresso.withValues(alpha: 0.4),
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: _espresso.withValues(alpha: 0.45),
                  ),
                  suffixIcon: _searchQuery.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 16),
                          onPressed: () => setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                          }),
                        ),
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  filled: true,
                  fillColor: _offWhite,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(19),
                    borderSide: const BorderSide(color: _borderGrey),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(19),
                    borderSide: const BorderSide(color: _borderGrey),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(19),
                    borderSide: const BorderSide(color: _turquoise),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          _buildToolbarMenu<_PriceBand>(
            icon: Icons.sell_outlined,
            label: _priceBand == _PriceBand.any ? 'Price' : _priceBand.label,
            active: _priceBand != _PriceBand.any,
            tooltip: 'Filter by price',
            values: _PriceBand.values,
            selected: _priceBand,
            labelFor: (band) => band.label,
            onSelected: (band) => setState(() => _priceBand = band),
          ),
          const SizedBox(width: 6),
          _buildToolbarMenu<_ResultSort>(
            icon: Icons.swap_vert_rounded,
            label: 'Sort',
            active: _sort != _ResultSort.recommended,
            tooltip: 'Sort: ${_sort.label}',
            values: _ResultSort.values,
            selected: _sort,
            labelFor: (sort) => sort.label,
            onSelected: (sort) => setState(() => _sort = sort),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbarMenu<T>({
    required IconData icon,
    required String label,
    required bool active,
    required String tooltip,
    required List<T> values,
    required T selected,
    required String Function(T) labelFor,
    required ValueChanged<T> onSelected,
  }) {
    return PopupMenuButton<T>(
      tooltip: tooltip,
      initialValue: selected,
      onSelected: onSelected,
      color: _white,
      itemBuilder: (context) => [
        for (final value in values)
          PopupMenuItem<T>(
            value: value,
            child: Text(
              labelFor(value),
              style: GoogleFonts.montserrat(
                fontSize: 13,
                fontWeight:
                    value == selected ? FontWeight.w700 : FontWeight.w500,
                color: value == selected ? _turquoise : _espresso,
              ),
            ),
          ),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: active ? _turquoise.withValues(alpha: 0.1) : _white,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: active ? _turquoise : _borderGrey),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: active ? _turquoise : _espresso),
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.montserrat(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: active ? _turquoise : _espresso,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFitBadge() {
    final shape = widget.headShapeProfile?.shortLabel ?? '';
    return Semantics(
      label: 'Good for a $shape head',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        decoration: BoxDecoration(
          color: _turquoise,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_rounded, size: 11, color: _white),
            const SizedBox(width: 3),
            Text(
              'GOOD FIT',
              style: GoogleFonts.montserrat(
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
                color: _white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMeasurementSummary(HeadMeasurementProfile measurement) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.straighten_outlined,
          size: 18,
          color: _turquoise,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _mySize != null && _hasMySizeMatch
                ? 'Your size is about ${_mySize.label}. Tap "My size" to see '
                    'only hats in stock that fit, including one-size styles.'
                : 'Size starting point: ${measurement.shortLabel}. ${measurement.guidance}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.montserrat(
              fontSize: 12,
              height: 1.35,
              color: _espresso.withValues(alpha: 0.72),
            ),
          ),
        ),
      ],
    );
  }

  /// One-liner showing active main filters, e.g. "Felt · Western · Cattleman's"
  String _activeFilterSummary() {
    final parts = <String>[];
    if (_filterHatType != null) parts.add(_filterHatType!);
    if (_filterWesternStyle != null) parts.add(_filterWesternStyle!);
    if (_filterCrownShape != null) parts.add(_filterCrownShape!);
    if (_filterBrimShape != null) parts.add(_filterBrimShape!);
    if (_filterCrownHeights.isNotEmpty) {
      parts
          .add(_filterCrownHeights.map((h) => formatMeasurement(h)).join(', '));
    }
    if (_filterBrimWidths.isNotEmpty) {
      parts.add(_filterBrimWidths.join(', '));
    }
    return parts.join(' · ');
  }

  bool _urlMatchesColorName(String url, String colorName) {
    final normalized = colorName.toLowerCase().trim();
    final slug = normalized.replaceAll(RegExp(r'[\s-]+'), '_');
    final compact = normalized.replaceAll(RegExp(r'[\s_-]+'), '');
    final haystack = url.toLowerCase();
    final words =
        normalized.split(RegExp(r'[\s_-]+')).where((w) => w.isNotEmpty);

    if (haystack.contains(slug) || haystack.contains(compact)) {
      return true;
    }
    return words.isNotEmpty && words.every((w) => haystack.contains(w));
  }

  String? _findProductImageForColor(dynamic hat, String colorName) {
    final images = hat['images']?['edges'] as List<dynamic>? ?? [];
    final normalized = colorName.toLowerCase().trim();
    final slug = normalized.replaceAll(RegExp(r'[\s-]+'), '_');
    final compact = normalized.replaceAll(RegExp(r'[\s_-]+'), '');
    final words =
        normalized.split(RegExp(r'[\s_-]+')).where((w) => w.isNotEmpty);

    String? bestMatch;
    var bestScore = 0;

    for (final edge in images) {
      final node = edge['node'];
      if (node == null) continue;
      final url = (node['url'] as String? ?? '').toLowerCase();
      final alt = (node['altText'] as String? ?? '').toLowerCase();
      if (url.isEmpty) continue;
      final haystack = '$url $alt';

      if (haystack.contains(slug) || haystack.contains(compact)) {
        return node['url'] as String;
      }

      final matchedWords = words.where((w) => haystack.contains(w)).length;
      if (matchedWords > bestScore && matchedWords == words.length) {
        bestScore = matchedWords;
        bestMatch = node['url'] as String;
      }
    }

    final featured = hat['featuredImage']?['url'] as String? ??
        hat['image']?['url'] as String?;
    if (featured != null &&
        featured.isNotEmpty &&
        _urlMatchesColorName(featured, colorName)) {
      return featured;
    }

    return bestMatch;
  }

  static bool _isRedColorName(String colorName) {
    final c = colorName.toLowerCase().trim();
    return c == 'red' ||
        c.startsWith('red ') ||
        c.endsWith(' red') ||
        c.contains(' red ');
  }

  String? _heroImageForHat(
    dynamic hat,
    List<({String color, String variantGid, String? imageUrl})> swatchColors,
  ) {
    if (_selectedColor != null) {
      for (final entry in swatchColors) {
        if (entry.color.toLowerCase() == _selectedColor!.toLowerCase()) {
          if (entry.imageUrl != null && entry.imageUrl!.isNotEmpty) {
            return entry.imageUrl;
          }
        }
      }
    }

    // Prefer a non-red variant image first
    for (final entry in swatchColors) {
      if (!_isRedColorName(entry.color) &&
          entry.imageUrl != null &&
          entry.imageUrl!.isNotEmpty) {
        return entry.imageUrl;
      }
    }

    // Fall back to any swatch image (including red) if no other option
    final featured = hat['featuredImage']?['url'] as String? ??
        hat['image']?['url'] as String?;
    for (final entry in swatchColors) {
      if (entry.imageUrl != null && entry.imageUrl!.isNotEmpty) {
        return entry.imageUrl;
      }
    }
    return featured;
  }

  List<String> _cardImageUrls(
    dynamic hat,
    String? heroUrl,
    List<({String color, String variantGid, String? imageUrl})> swatchColors,
  ) {
    final urls = <String>[];
    final seen = <String>{};

    void add(String? url) {
      if (url == null || url.isEmpty || seen.contains(url)) return;
      seen.add(url);
      urls.add(url);
    }

    add(heroUrl);
    for (final edge in hat['images']?['edges'] as List<dynamic>? ?? []) {
      add(edge['node']?['url'] as String?);
    }
    for (final entry in swatchColors) {
      add(entry.imageUrl);
    }
    return urls;
  }

  Widget _buildColorSwatchCircle({
    required String colorName,
  }) {
    final swatchColor = _mapColorNameToColor(colorName);

    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: swatchColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: _espresso.withValues(alpha: 0.22),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 2,
            offset: const Offset(0, 1),
          ),
        ],
      ),
    );
  }

  Color _mapColorNameToColor(String colorName) {
    final name = colorName.toLowerCase().trim();
    if (name.contains('black')) return const Color(0xFF1A1A1A);
    if (name.contains('mushroom')) return const Color(0xFFC4B5A5);
    if (name.contains('steel')) return const Color(0xFF8A939C);
    if (name.contains('light brown')) return const Color(0xFFB8956A);
    if (name.contains('silverbelly')) return const Color(0xFFD4CFC4);
    if (name.contains('sahara')) return const Color(0xFFC4A574);
    if (name.contains('granite')) return const Color(0xFF9A9A96);
    if (name.contains('chocolate') || name.contains('dark brown')) {
      return const Color(0xFF4E3629);
    }
    if (name.contains('brown')) return const Color(0xFF6B4423);
    if (name.contains('silver grey') ||
        name.contains('silver gray') ||
        name.contains('silver-grey') ||
        name.contains('silver-gray')) {
      return const Color(0xFFB0B3B5);
    }
    if (name.contains('grey') ||
        name.contains('gray') ||
        name.contains('sliver grey')) {
      return const Color(0xFF8E8E93);
    }
    if (name.contains('bone') ||
        name.contains('cream') ||
        name.contains('ivory') ||
        name.contains('white')) {
      return const Color(0xFFE5DDCB);
    }
    if (name.contains('stonewash') || name.contains('stone')) {
      return const Color(0xFF8FA1A6);
    }
    if (name.contains('burgundy') || name.contains('wine')) {
      return const Color(0xFF6B1D2F);
    }
    if (name.contains('cognac') || name.contains('chestnut')) {
      return const Color(0xFF8F4A24);
    }
    if (name.contains('sand') ||
        name.contains('natural') ||
        name.contains('tan') ||
        name.contains('fawn') ||
        name.contains('beige')) {
      return const Color(0xFFDFD5C6);
    }
    if (name.contains('pecan')) return const Color(0xFF8B5A2B);
    if (name.contains('caramel') ||
        name.contains('gold') ||
        name.contains('yellow')) {
      return const Color(0xFFC68E17);
    }
    if (name.contains('mist')) return const Color(0xFFE5E7E9);
    if (name.contains('sage') ||
        name.contains('olive') ||
        name.contains('green')) {
      return const Color(0xFF9CAF88);
    }
    if (name.contains('red')) return const Color(0xFFC0392B);
    if (name.contains('blue') || name.contains('navy')) {
      return const Color(0xFF1B4F72);
    }
    return Colors.grey.shade400;
  }

  Widget _buildCollapsibleSummaryFilters() {
    final isLaptop = AppBreakpoints.isLaptop(context);
    if (isLaptop) {
      return _buildLaptopFilterToolbar();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _summaryFiltersExpanded
                  ? _turquoise.withValues(alpha: 0.1)
                  : _offWhite,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _summaryFiltersExpanded ? _turquoise : _borderGrey,
                width: _summaryFiltersExpanded ? 1.5 : 1,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: Semantics(
                    button: true,
                    label: _summaryFiltersExpanded
                        ? 'Collapse filters'
                        : 'Expand filters',
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => setState(
                          () => _summaryFiltersExpanded =
                              !_summaryFiltersExpanded,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
                IgnorePointer(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.filter_list_rounded,
                        size: 15,
                        color: _summaryFiltersExpanded
                            ? _turquoise
                            : _espresso.withValues(alpha: 0.7),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'FILTERS',
                        style: GoogleFonts.montserrat(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          color:
                              _summaryFiltersExpanded ? _turquoise : _espresso,
                        ),
                      ),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: _summaryFiltersExpanded ? 0.5 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: _summaryFiltersExpanded
                              ? _turquoise
                              : _espresso.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_hasActiveFilters)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 1,
                          height: 18,
                          margin: const EdgeInsets.symmetric(horizontal: 8),
                          color: _borderGrey,
                        ),
                        GestureDetector(
                          onTap: _clearAllFilters,
                          behavior: HitTestBehavior.opaque,
                          child: Semantics(
                            button: true,
                            label: 'Clear filters',
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                'CLEAR',
                                style: GoogleFonts.montserrat(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.0,
                                  color: _turquoise,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        // When collapsed, show a compact one-liner of active search criteria
        // so users always know what they searched for without having to expand.
        if (!_summaryFiltersExpanded && _hasActiveMainFilters)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 2),
            child: Text(
              _activeFilterSummary(),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.montserrat(
                fontSize: 11,
                color: _turquoise.withValues(alpha: 0.80),
                fontWeight: FontWeight.w500,
                letterSpacing: 0.1,
              ),
            ),
          ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: _buildSummaryDropdowns(),
          ),
          crossFadeState: _summaryFiltersExpanded
              ? CrossFadeState.showSecond
              : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 220),
          sizeCurve: Curves.easeInOut,
        ),
      ],
    );
  }

  Widget _buildLaptopFilterToolbar() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _buildSummaryDropdowns()),
        if (_hasActiveFilters) ...[
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: GestureDetector(
              onTap: _clearAllFilters,
              behavior: HitTestBehavior.opaque,
              child: Semantics(
                button: true,
                label: 'Clear filters',
                child: Text(
                  'CLEAR',
                  style: GoogleFonts.montserrat(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: _turquoise,
                  ),
                ),
              ),
            ),
          ),
        ],
        if (_showsFineTuningTray) ...[
          const SizedBox(width: 6),
          FineTuningTray(
            compact: true,
            expanded: _fineTuningExpanded,
            onExpandedChanged: (open) =>
                setState(() => _fineTuningExpanded = open),
            crownHeights: _filterCrownHeights,
            brimWidths: _filterBrimWidths,
            crownHeightOptions: _crownHeightOptionsForFineTuning(),
            onChanged: _onFineTuningChanged,
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryDropdowns() {
    final isLaptop = AppBreakpoints.isLaptop(context);

    if (isLaptop) {
      return Row(
        children: [
          _buildSummaryDropdown(
            label: 'Type',
            value: _filterHatType ?? 'Any',
            onTap: _pickHatType,
          ),
          if (_showsWesternStyleFilter)
            _buildSummaryDropdown(
              label: 'Style',
              value: _filterWesternStyle ?? 'Any',
              onTap: _pickWesternStyle,
            ),
          if (_showsFineTuningTray) ...[
            _buildSummaryDropdown(
              label: 'Crown',
              value: _crownSummaryLabel(),
              onTap: _pickCrownShape,
            ),
            _buildSummaryDropdown(
              label: 'Brim',
              value: _brimSummaryLabel(),
              onTap: _pickBrimShape,
            ),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            _buildSummaryDropdown(
              label: 'Type',
              value: _filterHatType ?? 'Any',
              onTap: _pickHatType,
            ),
            if (_showsWesternStyleFilter)
              _buildSummaryDropdown(
                label: 'Style',
                value: _filterWesternStyle ?? 'Any',
                onTap: _pickWesternStyle,
              ),
          ],
        ),
        if (_showsFineTuningTray) ...[
          const SizedBox(height: 4),
          Row(
            children: [
              _buildSummaryDropdown(
                label: 'Crown',
                value: _crownSummaryLabel(),
                onTap: _pickCrownShape,
              ),
              _buildSummaryDropdown(
                label: 'Brim',
                value: _brimSummaryLabel(),
                onTap: _pickBrimShape,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryDropdown({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: _buildSummaryDropdownField(
          label: label,
          value: value,
          onTap: onTap,
        ),
      ),
    );
  }

  Widget _buildSummaryDropdownField({
    required String label,
    required String value,
    required VoidCallback onTap,
  }) {
    final isLaptop = AppBreakpoints.isLaptop(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label.toUpperCase(),
              style: GoogleFonts.montserrat(
                fontSize: 10,
                color: _turquoise,
                fontWeight: FontWeight.w700,
                letterSpacing: isLaptop ? 1.0 : 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(
                horizontal: isLaptop ? 6 : 7,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _borderGrey),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.montserrat(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: _espresso,
                        height: 1.0,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: _espresso.withValues(alpha: 0.45),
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

class _CardImageGallery extends StatefulWidget {
  const _CardImageGallery({
    required this.imageUrls,
    required this.cacheWidth,
  });

  final List<String> imageUrls;
  final int cacheWidth;

  @override
  State<_CardImageGallery> createState() => _CardImageGalleryState();
}

class _CardImageGalleryState extends State<_CardImageGallery> {
  static const _espresso = AppColors.espresso;
  static const _turquoise = AppColors.turquoise;

  late final PageController _pageController = PageController();
  int _pageIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) {
      return Center(
        child: Icon(
          Icons.image_outlined,
          color: _espresso.withValues(alpha: 0.15),
          size: 36,
        ),
      );
    }

    if (widget.imageUrls.length == 1) {
      return _buildImage(widget.imageUrls.first);
    }

    final showNavArrows = AppBreakpoints.isLaptop(context);
    final total = widget.imageUrls.length;

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _pageController,
          itemCount: total,
          onPageChanged: (index) => setState(() => _pageIndex = index),
          itemBuilder: (context, index) => _buildImage(widget.imageUrls[index]),
        ),
        // Page counter pill — mobile only (desktop has nav arrows instead).
        // Shown at all pages so users always know where they are.
        if (!showNavArrows)
          Positioned(
            top: 6,
            left: 8,
            child: Semantics(
              label: 'Image ${_pageIndex + 1} of $total',
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: 1.0,
                  duration: const Duration(milliseconds: 200),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _espresso.withValues(alpha: 0.52),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_pageIndex + 1} / $total',
                      style: GoogleFonts.montserrat(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                        letterSpacing: 0.3,
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (showNavArrows && _pageIndex > 0)
          Positioned(
            left: 4,
            top: 0,
            bottom: 0,
            child: Center(
              child: _buildGalleryNavButton(
                icon: Icons.chevron_left_rounded,
                onTap: () => _pageController.previousPage(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                ),
              ),
            ),
          ),
        if (showNavArrows && _pageIndex < widget.imageUrls.length - 1)
          Positioned(
            right: 4,
            top: 0,
            bottom: 0,
            child: Center(
              child: _buildGalleryNavButton(
                icon: Icons.chevron_right_rounded,
                onTap: () => _pageController.nextPage(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                ),
              ),
            ),
          ),
        if (widget.imageUrls.length > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.imageUrls.length, (index) {
                final active = index == _pageIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: active ? 8 : 6,
                  height: active ? 8 : 6,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active
                        ? _turquoise
                        : Colors.white.withValues(alpha: 0.70),
                    border: active
                        ? null
                        : Border.all(
                            color: _espresso.withValues(alpha: 0.25),
                            width: 0.5,
                          ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }

  Widget _buildGalleryNavButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Ink(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.82),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Icon(icon, size: 18, color: _espresso.withValues(alpha: 0.65)),
        ),
      ),
    );
  }

  Widget _buildImage(String url) {
    return Image.network(
      url,
      fit: BoxFit.contain,
      alignment: const Alignment(0.0, -0.2),
      cacheWidth: widget.cacheWidth,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => Center(
        child: Icon(
          Icons.image_outlined,
          color: _espresso.withValues(alpha: 0.15),
          size: 36,
        ),
      ),
    );
  }
}

enum _ResultSort {
  recommended('Recommended'),
  priceLow('Price: low to high'),
  priceHigh('Price: high to low'),
  newest('Newest'),
  bestSellers('Best sellers');

  const _ResultSort(this.label);
  final String label;
}

enum _PriceBand {
  any('Any price', 0, double.infinity),
  under100('Under \$100', 0, 100),
  from100to200('\$100 to \$200', 100, 200),
  from200to400('\$200 to \$400', 200, 400),
  over400('\$400 and up', 400, double.infinity);

  const _PriceBand(this.label, this.min, this.max);
  final String label;
  final double min;
  final double max;

  bool contains(double? price) => price != null && price >= min && price < max;
}

/// Grey placeholder shaped like a hat card, shown while results load.
class _SkeletonHatCard extends StatelessWidget {
  const _SkeletonHatCard();

  @override
  Widget build(BuildContext context) {
    final block = AppColors.espresso.withValues(alpha: 0.07);
    Widget bar(double widthFactor, double height) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: widthFactor,
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: block,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: Container(
              decoration: BoxDecoration(
                color: block,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(height: 12),
          bar(0.8, 12),
          const SizedBox(height: 8),
          bar(0.4, 14),
          const Spacer(flex: 3),
          Container(
            height: 34,
            decoration: BoxDecoration(
              color: block,
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ],
      ),
    );
  }
}
