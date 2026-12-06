import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config/app_breakpoints.dart';
import '../models/head_measurement_profile.dart';
import '../models/head_shape_profile.dart';
import '../theme/moon_ridge_logo_sizes.dart';
import '../theme/section_title_style.dart';
import '../theme/wizard_header_spacing.dart';
import 'head_measurement_screen.dart';
import '../services/fit_profile_store.dart';
import 'hat_input_screen.dart';
import '../theme/app_colors.dart';

class HeadShapeScreen extends StatefulWidget {
  const HeadShapeScreen({super.key});

  @override
  State<HeadShapeScreen> createState() => _HeadShapeScreenState();
}

class _HeadShapeScreenState extends State<HeadShapeScreen> {
  static const Color _espresso = AppColors.espresso;
  static const Color _surface = AppColors.surface;
  static const Color _accent = AppColors.turquoise;
  static const Color _bannerBg = AppColors.banner;
  static const Color _border = AppColors.border;

  int _currentQuestion = 0;
  String? _pressureLocation;
  bool? _rocks;
  bool? _sizesUp;
  String? _result;
  HeadShapeProfile? _profile;
  HeadMeasurementProfile? _measurementProfile;

  final List<Map<String, dynamic>> _questions = [
    {
      'question': 'Where do you usually feel pressure?',
      'options': [
        {'text': 'FOREHEAD & BACK', 'value': 'long_oval'},
        {'text': 'ON THE SIDES', 'value': 'round_oval'},
        {'text': 'EVEN ALL AROUND', 'value': 'regular_oval'},
        {'text': 'NOWHERE / FEELS LOOSE', 'value': 'loose'},
      ]
    },
    {
      'question': 'Does the hat rock side-to-side?',
      'options': [
        {'text': 'YES, IT ROCKS', 'value': true},
        {'text': 'NO, IT FEELS STABLE', 'value': false},
      ]
    },
    {
      'question': 'Do you often need to size up?',
      'options': [
        {'text': 'YES, I SIZE UP FOR COMFORT', 'value': true},
        {'text': 'NO, MY SIZE USUALLY WORKS', 'value': false},
      ]
    }
  ];

  TextStyle get _stepTitleStyle => SectionTitleStyle.playfairBold(
        fontSize: SectionTitleStyle.wizard,
      );

  bool _useCompactOptions(BuildContext context) =>
      kIsWeb && AppBreakpoints.isTablet(context);

  double _optionButtonHeight(BuildContext context) =>
      _useCompactOptions(context) ? 44 : 52;

  TextStyle _buttonLabelStyle(BuildContext context) => GoogleFonts.montserrat(
        fontSize: _useCompactOptions(context) ? 11 : 13,
        fontWeight: FontWeight.w700,
        letterSpacing: _useCompactOptions(context) ? 0.9 : 1.0,
        color: _espresso,
      );

  double _optionsMaxWidth(BuildContext context) {
    if (_useCompactOptions(context)) return 340;
    return double.infinity;
  }

  void _answerQuestion(dynamic value) {
    setState(() {
      if (_currentQuestion == 0) _pressureLocation = value;
      if (_currentQuestion == 1) _rocks = value;
      if (_currentQuestion == 2) _sizesUp = value;

      if (_currentQuestion < _questions.length - 1) {
        _currentQuestion++;
      } else {
        _calculateResult();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _restore(FitProfileStore.current.value);
    FitProfileStore.load().then((saved) {
      if (!mounted || _result != null || _currentQuestion > 0) return;
      setState(() => _restore(saved));
    });
  }

  /// Opens straight on the saved result so the quiz is only taken once.
  void _restore(FitProfile? saved) {
    final shape = saved?.shape;
    if (shape == null) return;
    _profile = shape;
    _result = shape.label;
    _measurementProfile = saved?.measurement;
  }

  void _persist() {
    FitProfileStore.save(shape: _profile, measurement: _measurementProfile);
  }

  void _calculateResult() {
    if (_pressureLocation == 'long_oval' ||
        _rocks == true ||
        _sizesUp == true) {
      _result = 'LONG OVAL';
      _profile = HeadShapeProfile.longOval;
    } else if (_pressureLocation == 'round_oval') {
      _result = 'ROUND OVAL';
      _profile = HeadShapeProfile.roundOval;
    } else {
      _result = 'REGULAR OVAL';
      _profile = HeadShapeProfile.regularOval;
    }
    _persist();
  }

  void _reset() {
    setState(() {
      _currentQuestion = 0;
      _pressureLocation = null;
      _rocks = null;
      _sizesUp = null;
      _result = null;
      _profile = null;
      _measurementProfile = null;
    });
    FitProfileStore.clear();
  }

  void _continueToStyles() {
    final profile = _profile;
    if (profile == null) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HatInputScreen(
          headShapeProfile: profile,
          headMeasurementProfile: _measurementProfile,
        ),
      ),
    );
  }

  Future<void> _addMeasurement() async {
    final profile = _profile;
    if (profile == null) return;

    final measurement =
        await Navigator.of(context).push<HeadMeasurementProfile>(
      MaterialPageRoute(
        builder: (_) => HeadMeasurementScreen(
          headShapeProfile: profile,
          initialMeasurement: _measurementProfile,
        ),
      ),
    );

    if (!mounted || measurement == null) return;

    setState(() {
      _measurementProfile = measurement;
    });
    _persist();
  }

  PreferredSizeWidget _buildAppBar() {
    final useTopNav = AppBreakpoints.useWebTopNavigation(context);
    if (useTopNav) {
      return AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: _espresso,
        toolbarHeight: 50,
        centerTitle: true,
        title: Text(
          'LEARN YOUR HEAD SHAPE',
          style: GoogleFonts.montserrat(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
            color: _espresso,
          ),
        ),
      );
    }

    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: _espresso,
      toolbarHeight:
          MoonRidgeLogoSizes.secondaryAppBar + WizardHeaderSpacing.gap + 18,
      centerTitle: true,
      title: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/Moon Ridge Header Logo.png',
            height: MoonRidgeLogoSizes.secondaryAppBar,
          ),
          const SizedBox(height: WizardHeaderSpacing.gap),
          Text(
            'LEARN YOUR HEAD SHAPE',
            style: GoogleFonts.montserrat(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 2,
              color: _espresso,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _surface,
      appBar: _buildAppBar(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_result == null) _buildProgressBar(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final content = Padding(
                  padding: WizardHeaderSpacing.screenBody,
                  child:
                      _result == null ? _buildQuestionnaire() : _buildResult(),
                );
                // On roomy web layouts, center the content vertically instead
                // of leaving a large empty void below it.
                final centerVertically = _useCompactOptions(context);
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(minHeight: constraints.maxHeight),
                    child: centerVertically
                        ? IntrinsicHeight(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [content],
                            ),
                          )
                        : content,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    final current = _currentQuestion + 1;
    final total = _questions.length;
    return Semantics(
      label: 'Question $current of $total',
      value: '$current of $total',
      child: LinearProgressIndicator(
        value: current / total,
        backgroundColor: Colors.grey[200],
        valueColor: const AlwaysStoppedAnimation<Color>(_accent),
        minHeight: 3,
      ),
    );
  }

  Widget _buildQuestionnaire() {
    final currentQ = _questions[_currentQuestion];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'QUESTION ${_currentQuestion + 1} OF ${_questions.length}',
          textAlign: TextAlign.center,
          style: GoogleFonts.montserrat(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.6,
            color: _espresso.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(
            currentQ['question'] as String,
            textAlign: TextAlign.center,
            style: _stepTitleStyle,
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: _optionsMaxWidth(context),
            ),
            child: Column(
              children: (currentQ['options'] as List).map((option) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: _useCompactOptions(context) ? 10 : 14,
                  ),
                  child: _buildOptionCard(
                    context: context,
                    label: option['text'] as String,
                    onTap: () => _answerQuestion(option['value']),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        if (_currentQuestion == 0) ...[
          const SizedBox(height: 4),
          _buildFitGuidanceNote(),
        ],
      ],
    );
  }

  Widget _buildFitGuidanceNote() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bannerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: _accent,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'This is about how hats feel on your head, not your face shape. '
              'Think about pressure points when wearing a real hat.',
              style: GoogleFonts.montserrat(
                fontSize: 14,
                height: 1.5,
                color: _espresso.withValues(alpha: 0.82),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOptionCard({
    required BuildContext context,
    required String label,
    required VoidCallback onTap,
  }) {
    final compact = _useCompactOptions(context);
    return Semantics(
      button: true,
      label: label,
      child: SizedBox(
        width: double.infinity,
        height: _optionButtonHeight(context),
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: _espresso,
            backgroundColor: Colors.transparent,
            side: BorderSide(
              color: _espresso.withValues(alpha: 0.35),
              width: 1,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 14,
              vertical: compact ? 8 : 10,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(compact ? 24 : 4),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: _buttonLabelStyle(context),
          ),
        ),
      ),
    );
  }

  Widget _buildResult() {
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          'YOUR PROBABLE SHAPE',
          style: GoogleFonts.montserrat(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.8,
            color: _espresso.withValues(alpha: 0.55),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          _result!,
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            fontSize: 36,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            color: _espresso,
          ),
        ),
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            _getRecommendation(),
            textAlign: TextAlign.center,
            style: GoogleFonts.montserrat(
              fontSize: 14,
              height: 1.55,
              color: _espresso.withValues(alpha: 0.82),
            ),
          ),
        ),
        if (_measurementProfile != null) ...[
          const SizedBox(height: 24),
          _buildMeasurementSummary(),
        ],
        const SizedBox(height: 32),
        _buildPrimaryButton('FIND MY HAT', _continueToStyles),
        const SizedBox(height: 8),
        Text(
          'Saved on this phone. Your fit shapes what we show you first.',
          textAlign: TextAlign.center,
          style: GoogleFonts.montserrat(
            fontSize: 12,
            color: _espresso.withValues(alpha: 0.42),
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        _buildSecondaryButton(
          _measurementProfile == null
              ? 'ADD SIZE MEASUREMENT'
              : 'EDIT SIZE MEASUREMENT',
          _addMeasurement,
        ),
        const SizedBox(height: 12),
        _buildSecondaryButton('RETAKE THE QUIZ', _reset),
      ],
    );
    // Keep the result readable and buttons from stretching on wide web layouts.
    if (!_useCompactOptions(context)) return column;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: column,
      ),
    );
  }

  Widget _buildMeasurementSummary() {
    final measurement = _measurementProfile;
    if (measurement == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _bannerBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.straighten_outlined,
            color: _accent,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SIZE STARTING POINT',
                  style: GoogleFonts.montserrat(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: _espresso,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  measurement.shortLabel,
                  style: GoogleFonts.montserrat(
                    fontSize: 14,
                    height: 1.45,
                    fontWeight: FontWeight.w600,
                    color: _espresso.withValues(alpha: 0.82),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _espresso,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
          elevation: 0,
        ),
        child: Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }

  Widget _buildSecondaryButton(String label, VoidCallback onPressed) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: _espresso,
          side: const BorderSide(color: _espresso, width: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(30),
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }

  String _getRecommendation() {
    final profile = _profile;
    if (profile == null) return '';
    return '${profile.summary}\n\n${profile.fitGuidance}';
  }
}
