import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:ui';
import '../services/tracking_service.dart';
import '../services/language_service.dart';
import '../theme/app_theme.dart';

class TrackingScreen extends StatefulWidget {
  const TrackingScreen({super.key});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  DateTime _selectedMonth = DateTime.now();

  // Colors for each status
  static const Color successColor = Color(0xFF4CAF50);
  static const Color slipColor = Color(0xFFFFC107);
  static const Color relapseColor = Color(0xFFF44336);
  static const Color unknownColor = Color(0xFF9E9E9E);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    _animationController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<TrackingService>(context, listen: false).loadRecords();
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Color _getStatusColor(DayStatus status) {
    switch (status) {
      case DayStatus.success:
        return successColor;
      case DayStatus.slip:
        return slipColor;
      case DayStatus.relapse:
        return relapseColor;
      case DayStatus.unknown:
        return unknownColor;
    }
  }

  IconData _getStatusIcon(DayStatus status) {
    switch (status) {
      case DayStatus.success:
        return Icons.check_circle_rounded;
      case DayStatus.slip:
        return Icons.warning_rounded;
      case DayStatus.relapse:
        return Icons.heart_broken_rounded;
      case DayStatus.unknown:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context);
    final isDark = lang.isDarkMode;

    // Localized strings
    String title = lang.currentLanguage == AppLanguage.arabic
        ? 'المتابعة'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'بەدواداچوون'
            : 'Tracking';

    return Directionality(
      textDirection: lang.textDirection,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: AppDesign.scaffoldGradient(isDark: isDark),
          ),
          child: Stack(
            children: [
              // ── Premium ambient glow orbs for depth ──
              Positioned(
                top: -100,
                right: -80,
                child: Container(
                  width: 320,
                  height: 320,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        (isDark
                                ? AppDesign.accent
                                : AppDesign.primary)
                            .withOpacity(isDark ? 0.12 : 0.09),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 220,
                left: -120,
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        (isDark
                                ? const Color(0xFF818CF8)
                                : const Color(0xFFA78BFA))
                            .withOpacity(isDark ? 0.09 : 0.07),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -120,
                left: -80,
                child: Container(
                  width: 340,
                  height: 340,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        (isDark
                                ? const Color(0xFF6366F1)
                                : AppDesign.accent)
                            .withOpacity(isDark ? 0.10 : 0.07),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 120,
                right: -100,
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        (isDark
                                ? const Color(0xFFC084FC)
                                : const Color(0xFFF59E0B))
                            .withOpacity(isDark ? 0.07 : 0.05),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),

              SafeArea(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Column(
                    children: [
                      _buildHeader(lang, isDark, title),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(
                              left: 20, right: 20, top: 0, bottom: 120),
                          child: Column(
                            children: [
                              const SizedBox(height: 10),
                              _buildProgressHero(lang, isDark),
                              const SizedBox(height: 18),
                              _buildSummaryCards(lang, isDark),
                              const SizedBox(height: 24),
                              _buildCalendar(lang, isDark),
                              const SizedBox(height: 120),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        floatingActionButton: _buildRecordButton(lang, isDark),
      ),
    );
  }

  Widget _buildHeader(LanguageService lang, bool isDark, String title) {
    final subtitle = lang.currentLanguage == AppLanguage.arabic
        ? 'خريطة واضحة لأيامك وانتصاراتك'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'نەخشەیەکی ڕوون بۆ ڕۆژ و سەرکەوتنەکانت'
            : 'A clear map of your progress';

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          Colors.white.withOpacity(0.14),
                          Colors.white.withOpacity(0.06),
                        ]
                      : [
                          Colors.white,
                          const Color(0xFFE8F4F2),
                        ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.18)
                      : Colors.white.withOpacity(0.9),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (isDark ? Colors.black : AppDesign.primary)
                        .withOpacity(isDark ? 0.28 : 0.10),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.white.withOpacity(isDark ? 0.04 : 0.7),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Icon(
                lang.isRTL ? Icons.arrow_forward_rounded : Icons.arrow_back_rounded,
                color: isDark ? Colors.white : const Color(0xFF064E3B),
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: lang.getTextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: isDark ? Colors.white : const Color(0xFF064E3B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: lang.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white54 : const Color(0xFF059669),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressHero(LanguageService lang, bool isDark) {
    return Consumer<TrackingService>(
      builder: (context, trackingService, child) {
        final success = trackingService.getSuccessCount();
        final slips = trackingService.getSlipCount();
        final relapses = trackingService.getRelapseCount();
        final unknown = trackingService.getUnknownCount();
        final total = success + slips + relapses + unknown;
        // Stability rate: success days / total recorded days
        // Only count days that were actually recorded (exclude unknown)
        final recordedTotal = success + slips + relapses;
        final rate = recordedTotal == 0
            ? 0.0
            : (success / recordedTotal).clamp(0.0, 1.0);
        final title = lang.currentLanguage == AppLanguage.arabic
            ? 'كل يوم تسجله هو خطوة وعي'
            : lang.currentLanguage == AppLanguage.kurdish
                ? 'هەر ڕۆژێک تۆماری دەکەیت هەنگاوێکی ئاگاییە'
                : 'Every recorded day builds awareness';
        final subtitle = lang.currentLanguage == AppLanguage.arabic
            ? 'نسبة الثبات ${(rate * 100).toInt()}%'
            : lang.currentLanguage == AppLanguage.kurdish
                ? 'ڕێژەی جێگیری ${(rate * 100).toInt()}%'
                : 'Steady rate ${(rate * 100).toInt()}%';

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      AppDesign.accent,
                      AppDesign.primaryDark,
                      const Color(0xFF1F2937)
                    ]
                  : [
                      AppDesign.accent,
                      AppDesign.primary,
                      const Color(0xFFF59E0B)
                    ],
            ),
            boxShadow: [
              BoxShadow(
                color: AppDesign.primary.withOpacity(0.38),
                blurRadius: 36,
                offset: const Offset(0, 18),
              ),
              BoxShadow(
                color: const Color(0xFFF59E0B).withOpacity(isDark ? 0.14 : 0.22),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              // Inner glow orbs for premium depth
              Positioned(
                top: -30,
                right: -30,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Colors.white.withOpacity(0.18),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -40,
                left: -20,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFF59E0B).withOpacity(0.22),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
              // Content row (on top of all overlays)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 88,
                      height: 88,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: rate,
                            strokeWidth: 8,
                            backgroundColor: Colors.white.withOpacity(0.20),
                            valueColor:
                                const AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                          Center(
                            child: Text(
                              '${(rate * 100).toInt()}%',
                              style: lang.getTextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: lang.getTextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            subtitle,
                            style: lang.getTextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withOpacity(0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryCards(LanguageService lang, bool isDark) {
    return Consumer<TrackingService>(
      builder: (context, trackingService, child) {
        // Localized labels
        String successLabel = lang.currentLanguage == AppLanguage.arabic
            ? 'نجاح'
            : lang.currentLanguage == AppLanguage.kurdish
                ? 'سەرکەوتن'
                : 'Success';
        String slipLabel = lang.currentLanguage == AppLanguage.arabic
            ? 'زلة'
            : lang.currentLanguage == AppLanguage.kurdish
                ? 'زەلە'
                : 'Slip';
        String relapseLabel = lang.currentLanguage == AppLanguage.arabic
            ? 'انتكاسة'
            : lang.currentLanguage == AppLanguage.kurdish
                ? 'شکست'
                : 'Relapse';
        String unknownLabel = lang.currentLanguage == AppLanguage.arabic
            ? 'غائب'
            : lang.currentLanguage == AppLanguage.kurdish
                ? 'نادیار'
                : 'Unknown';

        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 1.55,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          children: [
            _buildSummaryCard(
              lang,
              isDark,
              icon: Icons.check_circle_rounded,
              count: trackingService.getSuccessCount(),
              label: successLabel,
              color: successColor,
            ),
            _buildSummaryCard(
              lang,
              isDark,
              icon: Icons.warning_rounded,
              count: trackingService.getSlipCount(),
              label: slipLabel,
              color: slipColor,
            ),
            _buildSummaryCard(
              lang,
              isDark,
              icon: Icons.heart_broken_rounded,
              count: trackingService.getRelapseCount(),
              label: relapseLabel,
              color: relapseColor,
            ),
            _buildSummaryCard(
              lang,
              isDark,
              icon: Icons.help_outline_rounded,
              count: trackingService.getUnknownCount(),
              label: unknownLabel,
              color: unknownColor,
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummaryCard(
    LanguageService lang,
    bool isDark, {
    required IconData icon,
    required int count,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  const Color(0xFF142029),
                  const Color(0xFF0F1A22),
                ]
              : [
                  Colors.white,
                  const Color(0xFFF7FAF9),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? color.withOpacity(0.20)
              : color.withOpacity(0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(isDark ? 0.16 : 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.22 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Subtle top accent line — glowing
          Positioned(
            top: 0,
            left: 14,
            right: 14,
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color.withOpacity(0),
                    color.withOpacity(0.8),
                    color.withOpacity(0),
                  ],
                ),
                borderRadius: BorderRadius.circular(2),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.5),
                    blurRadius: 6,
                    spreadRadius: 1,
                  ),
                ],
              ),
            ),
          ),
          // Accent glow orb in background
          Positioned(
            top: -10,
            right: -10,
            child: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    color.withOpacity(isDark ? 0.18 : 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          // Content — proper spacing between icon and text for mobile
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      color.withOpacity(isDark ? 0.32 : 0.22),
                      color.withOpacity(isDark ? 0.14 : 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: color.withOpacity(isDark ? 0.3 : 0.24),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(isDark ? 0.2 : 0.14),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      count.toString(),
                      style: lang.getTextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      label,
                      style: lang.getTextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCalendar(LanguageService lang, bool isDark) {
    return Consumer<TrackingService>(
      builder: (context, trackingService, child) {
        // Month names
        final monthNames = lang.currentLanguage == AppLanguage.arabic
            ? [
                'يناير',
                'فبراير',
                'مارس',
                'أبريل',
                'مايو',
                'يونيو',
                'يوليو',
                'أغسطس',
                'سبتمبر',
                'أكتوبر',
                'نوفمبر',
                'ديسمبر'
              ]
            : lang.currentLanguage == AppLanguage.kurdish
                ? [
                    'کانوونی دووەم',
                    'شوبات',
                    'ئازار',
                    'نیسان',
                    'ئایار',
                    'حوزەیران',
                    'تەمووز',
                    'ئاب',
                    'ئەیلوول',
                    'تشرینی یەکەم',
                    'تشرینی دووەم',
                    'کانوونی یەکەم'
                  ]
                : [
                    'January',
                    'February',
                    'March',
                    'April',
                    'May',
                    'June',
                    'July',
                    'August',
                    'September',
                    'October',
                    'November',
                    'December'
                  ];

        // Day names
        final dayNames = lang.currentLanguage == AppLanguage.arabic
            ? ['ح', 'ن', 'ث', 'ر', 'خ', 'ج', 'س']
            : lang.currentLanguage == AppLanguage.kurdish
                ? ['ی', 'د', 'س', 'چ', 'پ', 'ه', 'ش']
                : ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

        final firstDayOfMonth =
            DateTime(_selectedMonth.year, _selectedMonth.month, 1);
        final daysInMonth =
            DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;
        final startingWeekday = firstDayOfMonth.weekday % 7;

        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF142029),
                      const Color(0xFF0F1A22),
                    ]
                  : [
                      Colors.white,
                      const Color(0xFFF0F7F6),
                    ],
            ),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(
              color: isDark
                  ? Colors.white.withOpacity(0.08)
                  : const Color(0xFFD1FAE5),
            ),
            boxShadow: [
              BoxShadow(
                color:
                    const Color(0xFF059669).withOpacity(isDark ? 0.10 : 0.12),
                blurRadius: 26,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            children: [
              // Month navigation
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildMonthNavButton(
                    lang,
                    isDark,
                    lang.isRTL ? Icons.chevron_right : Icons.chevron_left,
                    () {
                      setState(() {
                        _selectedMonth = DateTime(
                            _selectedMonth.year, _selectedMonth.month - 1);
                      });
                    },
                  ),
                  Text(
                    '${monthNames[_selectedMonth.month - 1]} ${_selectedMonth.year}',
                    style: lang.getTextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  _buildMonthNavButton(
                    lang,
                    isDark,
                    lang.isRTL ? Icons.chevron_left : Icons.chevron_right,
                    () {
                      setState(() {
                        _selectedMonth = DateTime(
                            _selectedMonth.year, _selectedMonth.month + 1);
                      });
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Day headers
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: dayNames
                    .map((day) => SizedBox(
                          width: 36,
                          child: Text(
                            day,
                            textAlign: TextAlign.center,
                            style: lang.getTextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white54 : Colors.black45,
                            ),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              // Calendar grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  childAspectRatio: 1,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: 42, // 6 weeks max
                itemBuilder: (context, index) {
                  final dayNumber = index - startingWeekday + 1;

                  if (dayNumber < 1 || dayNumber > daysInMonth) {
                    return const SizedBox();
                  }

                  final date = DateTime(
                      _selectedMonth.year, _selectedMonth.month, dayNumber);
                  final status = trackingService.getDayStatus(date);
                  final isToday = _isToday(date);
                  final isFuture = date.isAfter(DateTime.now());

                  return GestureDetector(
                    onTap: isFuture
                        ? null
                        : () =>
                            _showDayStatusDialog(date, status, lang, isDark),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: isFuture
                            ? null
                            : LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  _getStatusColor(status).withOpacity(
                                      status == DayStatus.unknown ? 0.10 : 0.26),
                                  _getStatusColor(status).withOpacity(
                                      status == DayStatus.unknown ? 0.05 : 0.14),
                                ],
                              ),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: isToday
                              ? AppDesign.primary
                              : (isFuture
                                  ? Colors.transparent
                                  : _getStatusColor(status).withOpacity(0.28)),
                          width: isToday ? 2 : 1,
                        ),
                        boxShadow: !isFuture && status != DayStatus.unknown
                            ? [
                                BoxShadow(
                                    color: _getStatusColor(status)
                                        .withOpacity(0.28),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4)),
                                BoxShadow(
                                    color: _getStatusColor(status)
                                        .withOpacity(0.12),
                                    blurRadius: 4,
                                    spreadRadius: 1,
                                    offset: Offset.zero),
                              ]
                            : (isToday
                                ? [
                                    BoxShadow(
                                        color: AppDesign.primary
                                            .withOpacity(0.3),
                                        blurRadius: 10,
                                        offset: const Offset(0, 3)),
                                  ]
                                : null),
                      ),
                      child: Center(
                        child: Text(
                          dayNumber.toString(),
                          style: lang.getTextStyle(
                            fontSize: 14,
                            fontWeight:
                                isToday ? FontWeight.bold : FontWeight.normal,
                            color: isFuture
                                ? (isDark ? Colors.white24 : Colors.black26)
                                : (isDark ? Colors.white : Colors.black87),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),
              // Legend
              Wrap(
                spacing: 16,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _buildLegendItem(
                      successColor,
                      lang.currentLanguage == AppLanguage.arabic
                          ? 'نجاح'
                          : lang.currentLanguage == AppLanguage.kurdish
                              ? 'سەرکەوتن'
                              : 'Success',
                      lang,
                      isDark),
                  _buildLegendItem(
                      slipColor,
                      lang.currentLanguage == AppLanguage.arabic
                          ? 'زلة'
                          : lang.currentLanguage == AppLanguage.kurdish
                              ? 'زەلە'
                              : 'Slip',
                      lang,
                      isDark),
                  _buildLegendItem(
                      relapseColor,
                      lang.currentLanguage == AppLanguage.arabic
                          ? 'انتكاسة'
                          : lang.currentLanguage == AppLanguage.kurdish
                              ? 'شکست'
                              : 'Relapse',
                      lang,
                      isDark),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // Glassmorphism month navigation button
  Widget _buildMonthNavButton(
      LanguageService lang, bool isDark, IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    Colors.white.withOpacity(0.12),
                    Colors.white.withOpacity(0.05),
                  ]
                : [
                    Colors.white,
                    const Color(0xFFE8F4F2),
                  ],
          ),
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.15)
                : AppDesign.primary.withOpacity(0.2),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: AppDesign.primary.withOpacity(isDark ? 0.1 : 0.08),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: isDark ? Colors.white : const Color(0xFF12312E),
          size: 20,
        ),
      ),
    );
  }

  Widget _buildLegendItem(
      Color color, String label, LanguageService lang, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  Colors.white.withOpacity(0.08),
                  Colors.white.withOpacity(0.03),
                ]
              : [
                  color.withOpacity(0.12),
                  color.withOpacity(0.05),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: color.withOpacity(isDark ? 0.25 : 0.2),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  color,
                  Color.lerp(color, Colors.black, 0.25)!,
                ],
              ),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.5),
                  blurRadius: 4,
                  spreadRadius: 0.5,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: lang.getTextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  Widget _buildRecordButton(LanguageService lang, bool isDark) {
    return Consumer<TrackingService>(
      builder: (context, trackingService, child) {
        final isRecorded = trackingService.isTodayRecorded();
        final accent = isRecorded ? successColor : AppDesign.primary;

        return FloatingActionButton.extended(
          onPressed: () => _showStatusModal(lang, isDark),
          backgroundColor: accent,
          foregroundColor: Colors.white,
          elevation: 6,
          highlightElevation: 10,
          icon: Icon(
            isRecorded ? Icons.check : Icons.add,
            color: Colors.white,
          ),
          label: Text(
            lang.currentLanguage == AppLanguage.arabic
                ? (isRecorded ? 'تم التسجيل' : 'سجّل اليوم')
                : lang.currentLanguage == AppLanguage.kurdish
                    ? (isRecorded ? 'تۆمارکرا' : 'ئەمڕۆ تۆماربکە')
                    : (isRecorded ? 'Recorded' : 'Record Today'),
            style: lang.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        );
      },
    );
  }

  void _showStatusModal(LanguageService lang, bool isDark) {
    _showDayStatusDialog(DateTime.now(), DayStatus.unknown, lang, isDark);
  }

  void _showDayStatusDialog(DateTime date, DayStatus currentStatus,
      LanguageService lang, bool isDark) {
    // Question text
    String questionText = lang.currentLanguage == AppLanguage.arabic
        ? 'كيف كان يومك؟'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'ڕۆژەکەت چۆن بوو؟'
            : 'How was your day?';

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF1A2230),
                        const Color(0xFF141826),
                      ]
                    : [
                        Colors.white,
                        const Color(0xFFF7FAF9),
                      ],
              ),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark
                    ? Colors.white.withOpacity(0.08)
                    : const Color(0xFFD1FAE5),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.25),
                  blurRadius: 36,
                  offset: const Offset(0, 18),
                ),
                BoxShadow(
                  color: AppDesign.primary.withOpacity(0.12),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Date display — premium pill
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppDesign.primary.withOpacity(0.22),
                        AppDesign.primary.withOpacity(0.10),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppDesign.primary.withOpacity(0.3),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppDesign.primary.withOpacity(0.18),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    '${date.day}/${date.month}/${date.year}',
                    style: lang.getTextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppDesign.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // Question
                Text(
                  questionText,
                  style: lang.getTextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
                // Status buttons
                _buildStatusButton(
                  lang,
                  isDark,
                  date,
                  status: DayStatus.success,
                  label: lang.currentLanguage == AppLanguage.arabic
                      ? 'نجاح'
                      : lang.currentLanguage == AppLanguage.kurdish
                          ? 'سەرکەوتن'
                          : 'Success',
                  icon: Icons.check_circle_rounded,
                  color: successColor,
                  isSelected: currentStatus == DayStatus.success,
                ),
                const SizedBox(height: 12),
                _buildStatusButton(
                  lang,
                  isDark,
                  date,
                  status: DayStatus.slip,
                  label: lang.currentLanguage == AppLanguage.arabic
                      ? 'زلة'
                      : lang.currentLanguage == AppLanguage.kurdish
                          ? 'زەلە'
                          : 'Slip',
                  icon: Icons.warning_rounded,
                  color: slipColor,
                  isSelected: currentStatus == DayStatus.slip,
                ),
                const SizedBox(height: 12),
                _buildStatusButton(
                  lang,
                  isDark,
                  date,
                  status: DayStatus.relapse,
                  label: lang.currentLanguage == AppLanguage.arabic
                      ? 'انتكاسة'
                      : lang.currentLanguage == AppLanguage.kurdish
                          ? 'شکست'
                          : 'Relapse',
                  icon: Icons.heart_broken_rounded,
                  color: relapseColor,
                  isSelected: currentStatus == DayStatus.relapse,
                ),
                const SizedBox(height: 20),
                // Cancel button
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    lang.currentLanguage == AppLanguage.arabic
                        ? 'إلغاء'
                        : lang.currentLanguage == AppLanguage.kurdish
                            ? 'پاشگەزبوونەوە'
                            : 'Cancel',
                    style: lang.getTextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.white54 : Colors.black45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusButton(
    LanguageService lang,
    bool isDark,
    DateTime date, {
    required DayStatus status,
    required String label,
    required IconData icon,
    required Color color,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () async {
        await Provider.of<TrackingService>(context, listen: false)
            .setDayStatus(date, status);
        if (mounted) Navigator.pop(context);
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color,
                    Color.lerp(color, const Color(0xFFF59E0B), 0.3)!,
                  ],
                )
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    color.withOpacity(0.18),
                    color.withOpacity(0.08),
                  ],
                ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: color.withOpacity(isSelected ? 1.0 : 0.45),
            width: 2,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: color.withOpacity(0.5),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                    spreadRadius: 1,
                  ),
                  BoxShadow(
                    color: color.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : [
                  BoxShadow(
                    color: color.withOpacity(isDark ? 0.12 : 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : color,
              size: 24,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: lang.getTextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
