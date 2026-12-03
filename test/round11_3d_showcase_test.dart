import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_app/theme/app_theme.dart';
import 'package:recovery_app/widgets/clay_widgets.dart';

// Round 11 golden screenshots.
//
// The real HomeScreen / LoginScreen cannot be pumped in a widget test:
// LoginScreen builds AuthService(), whose constructor reads
// FirebaseAuth.instance / FirebaseFirestore.instance, and Firebase is
// not initialised under `flutter test`. So these goldens render a
// showcase built from the app's REAL theme tokens and REAL widgets
// (RaisedCard, RaisedPillButton, AppDesign gradients / shadows /
// decorations) at mobile size 390x844 — the exact 3D system the real
// screens use, since every screen reads the same AppDesign tokens.

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // AppDesign.light uses GoogleFonts Cairo, which tries to fetch the font
  // over the network — unavailable under flutter test. The showcases use
  // a plain ThemeData and rely only on AppDesign colours, shadows,
  // gradients and decorations.

  Future<void> setMobileSize(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('Round 11 3D showcase — home style', (tester) async {
    await setMobileSize(tester);
    await tester.pumpWidget(const _HomeShowcase());
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(_HomeShowcase),
      matchesGoldenFile('goldens/round11_home_showcase.png'),
    );
  });

  testWidgets('Round 11 3D showcase — login style', (tester) async {
    await setMobileSize(tester);
    await tester.pumpWidget(const _LoginShowcase());
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(_LoginShowcase),
      matchesGoldenFile('goldens/round11_login_showcase.png'),
    );
  });
}

class _HomeShowcase extends StatelessWidget {
  const _HomeShowcase();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppDesign.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppDesign.primary,
          brightness: Brightness.light,
        ),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppDesign.background,
          body: Stack(
            children: [
              SingleChildScrollView(
                padding:
                    const EdgeInsets.fromLTRB(16, 48, 16, 96),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header: logo chip + title + settings chip.
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: AppDesign.pillButtonDecoration(),
                          child: const Icon(Icons.favorite_rounded,
                              color: Colors.white, size: 24),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'یوسف دلێگەری',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppDesign.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          width: 44,
                          height: 44,
                          decoration: AppDesign.raisedCardDecoration(
                              isDark: false, radius: 16),
                          child: const Icon(Icons.settings_rounded,
                              color: AppDesign.primary, size: 22),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Search pill (L2 input).
                    Container(
                      height: 48,
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      decoration: AppDesign.inputDecoration(isDark: false),
                      child: const Row(
                        children: [
                          Icon(Icons.search_rounded,
                              color: AppDesign.textSecondary, size: 20),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'گەڕان: ناو، ژمارە، ناونیشان',
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: TextStyle(
                                  color: AppDesign.textSecondary,
                                  fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Filter pills.
                    Row(
                      children: [
                        const Expanded(
                          child: RaisedPillButton(
                            label: 'نزیکترین',
                            onPressed: null,
                            height: 42,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 42,
                            alignment: Alignment.center,
                            decoration: AppDesign.raisedCardDecoration(
                                isDark: false, radius: 999),
                            child: const Text('نۆترین',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppDesign.textPrimary)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            height: 42,
                            alignment: Alignment.center,
                            decoration: AppDesign.raisedCardDecoration(
                                isDark: false, radius: 999),
                            child: const Text('١٣ کڕیار',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppDesign.textPrimary)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Section header.
                    const Row(
                      children: [
                        Text(
                          'کڕیارەکان',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: AppDesign.textPrimary,
                          ),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Divider(
                              color: AppDesign.primary, thickness: 3),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Entrance3D(
                      index: 0,
                      child: _CustomerCard(
                        name: 'ڕەهێڵ',
                        phone: '0776 950 7045',
                        address: 'بێ ناونیشان  •  35.125096, 45.684796',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Entrance3D(
                      index: 1,
                      child: _CustomerCard(
                        name: 'کڕیار',
                        phone: '0773 134 2121',
                        address: 'بێ ناونیشان  •  35.125096, 45.684796',
                      ),
                    ),
                  ],
                ),
              ),
              // Floating bottom bar (L3 — most raised).
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: Container(
                  height: 64,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8),
                  decoration:
                      AppDesign.floatingBarDecoration(isDark: false),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _barItem(Icons.map_rounded, 'نەخشە', false),
                      _barItem(Icons.inventory_2_rounded, 'کاڵا', false),
                      _barItem(Icons.store_rounded, 'فرۆشگا', false),
                      _barItem(Icons.person_rounded, 'کڕیار', true),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: AppDesign.pillButtonDecoration(),
                        child: const Row(
                          children: [
                            Icon(Icons.add_rounded,
                                color: Colors.white, size: 18),
                            SizedBox(width: 4),
                            Text('نوێ',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _barItem(IconData icon, String label, bool active) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon,
            color: active
                ? AppDesign.primary
                : AppDesign.textSecondary,
            size: 22),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
            color: active
                ? AppDesign.primary
                : AppDesign.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.name,
    required this.phone,
    required this.address,
  });

  final String name;
  final String phone;
  final String address;

  @override
  Widget build(BuildContext context) {
    return RaisedCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: AppDesign.pillButtonDecoration(),
                alignment: Alignment.center,
                child: Text(
                  name.characters.first,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppDesign.textPrimary)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.phone_rounded,
                            size: 15, color: AppDesign.primary),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(phone,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: const TextStyle(
                                  fontSize: 14,
                                  color: AppDesign.textSecondary)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  gradient: AppDesign.glossyButtonGradient,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: AppDesign.buttonShadow,
                ),
                child: const Text('٣ ڕەنگە',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.location_on_rounded,
                  size: 16, color: AppDesign.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(address,
                    style: const TextStyle(
                        fontSize: 13, color: AppDesign.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: const [
              Expanded(
                child: RaisedPillButton(
                  label: 'پەیوەندی',
                  icon: Icons.call_rounded,
                  gradient: AppDesign.glossyGreenGradient,
                  onPressed: null,
                  height: 44,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: RaisedPillButton(
                  label: 'واتسئەپ',
                  icon: Icons.chat_rounded,
                  gradient: AppDesign.glossyGreenGradient,
                  onPressed: null,
                  height: 44,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: RaisedPillButton(
                  label: 'ڤایبەر',
                  icon: Icons.phone_in_talk_rounded,
                  gradient: AppDesign.glossyPurpleGradient,
                  onPressed: null,
                  height: 44,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('دەستکاری',
                  style: TextStyle(
                      color: AppDesign.textSecondary,
                      fontWeight: FontWeight.w600)),
              Text('سڕینەوە',
                  style: TextStyle(
                      color: Colors.red, fontWeight: FontWeight.w600)),
            ],
          ),
        ],
      ),
    );
  }
}

class _LoginShowcase extends StatelessWidget {
  const _LoginShowcase();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppDesign.background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppDesign.primary,
          brightness: Brightness.light,
        ),
      ),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppDesign.background,
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 72, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: AppDesign.pillButtonDecoration(),
                    child: const Icon(Icons.favorite_rounded,
                        color: Colors.white, size: 48),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'بەخێربێیتەوە',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: AppDesign.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'چوونەژوورەوە بۆ بەردەوامبوون',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 15, color: AppDesign.textSecondary),
                ),
                const SizedBox(height: 28),
                Entrance3D(
                  index: 0,
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration:
                        AppDesign.cardDecoration(isDark: false),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16),
                          decoration: AppDesign.inputDecoration(
                              isDark: false),
                          child: const Row(
                            children: [
                              Icon(Icons.email_outlined,
                                  color: AppDesign.primary, size: 20),
                              SizedBox(width: 10),
                              Text('ئیمەیڵ',
                                  style: TextStyle(
                                      color: AppDesign.textSecondary)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16),
                          decoration: AppDesign.inputDecoration(
                              isDark: false),
                          child: const Row(
                            children: [
                              Icon(Icons.lock_outline_rounded,
                                  color: AppDesign.primary, size: 20),
                              SizedBox(width: 10),
                              Text('وشەی نهێنی',
                                  style: TextStyle(
                                      color: AppDesign.textSecondary)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        const RaisedPillButton(
                          label: 'چوونەژوورەوە',
                          onPressed: null,
                          height: 56,
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: TextButton(
                            onPressed: null,
                            child: Text(
                              'هەژمارم نییە — هەژمار دروست بکە',
                              style: TextStyle(
                                  color: AppDesign.primary,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Row(
                  children: [
                    Expanded(child: Divider(color: AppDesign.border)),
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text('یان',
                          style: TextStyle(
                              color: AppDesign.textSecondary)),
                    ),
                    Expanded(child: Divider(color: AppDesign.border)),
                  ],
                ),
                const SizedBox(height: 24),
                Entrance3D(
                  index: 1,
                  child: Container(
                    height: 56,
                    decoration: AppDesign.raisedCardDecoration(
                        isDark: false, radius: AppDesign.radiusMd),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.g_mobiledata_rounded,
                            color: AppDesign.primary, size: 28),
                        SizedBox(width: 8),
                        Text('بە Google بچۆ ژوورەوە',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppDesign.textPrimary)),
                      ],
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
}
