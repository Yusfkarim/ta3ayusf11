import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/library_service.dart';
import '../services/language_service.dart';
import '../theme/app_theme.dart';
import 'components/book_card_item.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  String _selectedCategory = 'all';
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  int _refreshTick = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );
    _animationController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<LibraryService>(context, listen: false).loadData();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _refreshTick++);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _animationController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context);
    final isDark = lang.isDarkMode;

    final languageCode = lang.currentLanguage == AppLanguage.arabic
        ? 'arabic'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'kurdish'
            : 'english';

    String title = lang.currentLanguage == AppLanguage.arabic
        ? 'المكتبة'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'کتێبخانە'
            : 'Library';
    String allText = lang.currentLanguage == AppLanguage.arabic
        ? 'الكل'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'هەموو'
            : 'All';
    String noBooksText = lang.currentLanguage == AppLanguage.arabic
        ? 'لا توجد كتب'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'هیچ کتێبێک نییە'
            : 'No books available';
    String favoritesText = lang.currentLanguage == AppLanguage.arabic
        ? 'المفضلة'
        : lang.currentLanguage == AppLanguage.kurdish
            ? 'دڵخوازەکان'
            : 'Favorites';

    return Directionality(
      textDirection: lang.textDirection,
      child: Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: AppDesign.scaffoldGradient(isDark: isDark),
          ),
          child: SafeArea(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  _buildHeader(lang, isDark, title),
                  _buildCategoryTabs(
                      lang, isDark, languageCode, allText, favoritesText),
                  Expanded(
                    child: _buildBookGrid(
                        lang, isDark, languageCode, noBooksText),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(LanguageService lang, bool isDark, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppDesign.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(AppDesign.radiusMd),
              border: Border.all(
                color: isDark ? AppDesign.darkBorder : AppDesign.border,
              ),
              boxShadow: AppDesign.softShadow,
            ),
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: Icon(
                lang.isRTL ? Icons.arrow_forward_ios : Icons.arrow_back_ios_new,
                size: 18,
                color: isDark ? Colors.white : AppDesign.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: _isSearching
                ? TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: lang.getTextStyle(
                      color: isDark ? Colors.white : AppDesign.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: lang.currentLanguage == AppLanguage.kurdish
                          ? 'گەڕان...'
                          : (lang.currentLanguage == AppLanguage.arabic
                              ? 'بحث...'
                              : 'Search...'),
                      hintStyle: lang.getTextStyle(
                        color: (isDark ? Colors.white : AppDesign.textPrimary)
                            .withOpacity(0.45),
                      ),
                      filled: true,
                      fillColor:
                          isDark ? AppDesign.darkSurface : Colors.white,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius:
                            BorderRadius.circular(AppDesign.radiusMd),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) => setState(() {}),
                  )
                : Text(
                    title,
                    style: lang.getTextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : AppDesign.textPrimary,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: isDark ? AppDesign.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(AppDesign.radiusMd),
              border: Border.all(
                color: isDark ? AppDesign.darkBorder : AppDesign.border,
              ),
            ),
            child: IconButton(
              icon: Icon(
                _isSearching ? Icons.close_rounded : Icons.search_rounded,
                color: isDark ? Colors.white : AppDesign.textPrimary,
              ),
              onPressed: () {
                setState(() {
                  if (_isSearching) {
                    _searchController.clear();
                  }
                  _isSearching = !_isSearching;
                });
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabs(LanguageService lang, bool isDark,
      String languageCode, String allText, String favoritesText) {
    return Consumer<LibraryService>(
      builder: (context, libraryService, child) {
        final categories = libraryService.categories;

        return SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              _buildCategoryChip('all', allText, isDark, lang),
              _buildCategoryChip('favorites', favoritesText, isDark, lang),
              ...categories.map((cat) => _buildCategoryChip(
                    cat.id,
                    cat.getName(languageCode),
                    isDark,
                    lang,
                  )),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCategoryChip(
      String id, String name, bool isDark, LanguageService lang) {
    final isSelected = _selectedCategory == id;
    return GestureDetector(
      onTap: () => setState(() => _selectedCategory = id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          gradient: isSelected ? AppDesign.primaryGradient : null,
          color: isSelected
              ? null
              : (isDark ? AppDesign.darkSurface : Colors.white),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? Colors.transparent
                : (isDark ? AppDesign.darkBorder : AppDesign.border),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppDesign.primary.withOpacity(0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Text(
          name,
          style: lang.getTextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected
                ? Colors.white
                : (isDark ? Colors.white70 : AppDesign.textSecondary),
          ),
        ),
      ),
    );
  }

  Widget _buildBookGrid(LanguageService lang, bool isDark, String languageCode,
      String noBooksText) {
    return Consumer<LibraryService>(
      builder: (context, libraryService, child) {
        if (libraryService.isLoading && libraryService.books.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(color: AppDesign.primary),
          );
        }

        var books = libraryService.getBooksForCategory(_selectedCategory);

        if (_selectedCategory == 'favorites') {
          books = libraryService.books
              .where((b) => libraryService.isFavorite(b.id))
              .toList();
        }

        if (_isSearching && _searchController.text.isNotEmpty) {
          final query = _searchController.text.toLowerCase();
          books = books
              .where((b) =>
                  b.title.toLowerCase().contains(query) ||
                  b.author.toLowerCase().contains(query))
              .toList();
        }

        if (books.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppDesign.primary.withOpacity(0.12)
                        : AppDesign.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.menu_book_rounded,
                    size: 52,
                    color: isDark
                        ? AppDesign.accent.withOpacity(0.7)
                        : AppDesign.primary.withOpacity(0.55),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  noBooksText,
                  style: lang.getTextStyle(
                    fontSize: 16,
                    color: isDark ? Colors.white54 : AppDesign.textSecondary,
                  ),
                ),
              ],
            ),
          );
        }

        return GridView.builder(
          key: ValueKey('books_$_refreshTick'),
          padding:
              const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 120),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 0.55,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
          ),
          itemCount: books.length,
          itemBuilder: (context, index) {
            final book = books[index];
            return BookCardItem(
              key: ValueKey('${book.id}_$_refreshTick'),
              book: book,
              lang: lang,
              isDark: isDark,
              libraryService: libraryService,
            );
          },
        );
      },
    );
  }
}
