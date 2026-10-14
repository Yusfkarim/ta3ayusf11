import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../../services/library_service.dart';
import '../../services/language_service.dart';
import '../../services/download_service.dart';
import '../../theme/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../pdf_reader_screen.dart';

class BookCardItem extends StatefulWidget {
  final Book book;
  final LanguageService lang;
  final bool isDark;
  final LibraryService libraryService;

  const BookCardItem({
    super.key,
    required this.book,
    required this.lang,
    required this.isDark,
    required this.libraryService,
  });

  @override
  State<BookCardItem> createState() => _BookCardItemState();
}

class _BookCardItemState extends State<BookCardItem> with WidgetsBindingObserver {
  bool _isDownloaded = false;
  bool _isDownloading = false;
  double _progress = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkDownloadStatus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _checkDownloadStatus();
  }

  @override
  void didUpdateWidget(covariant BookCardItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.book.id != widget.book.id) {
      _checkDownloadStatus();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkDownloadStatus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _checkDownloadStatus() async {
    if (kIsWeb) {
      if (mounted) setState(() => _isDownloaded = true);
      return;
    }
    final downloaded = await DownloadService.isBookDownloaded(widget.book.id);
    if (mounted && downloaded != _isDownloaded && !_isDownloading) {
      setState(() => _isDownloaded = downloaded);
    }
  }

  Future<void> _startDownload() async {
    final url = widget.book.downloadUrl ?? widget.book.pdfUrl;
    if (url == null || url.isEmpty) return;

    if (kIsWeb) {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isDownloading = true;
        _progress = 0.0;
      });
    }

    final success = await DownloadService.downloadBook(
      downloadUrl: url,
      bookId: widget.book.id,
      onProgress: (progress) {
        if (mounted) {
          setState(() => _progress = progress);
        }
      },
    );

    if (mounted) {
      setState(() {
        _isDownloading = false;
        _isDownloaded = success;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? (widget.lang.currentLanguage == AppLanguage.kurdish
                    ? 'داگرتن سەرکەوتوو بوو'
                    : (widget.lang.currentLanguage == AppLanguage.arabic
                        ? 'تم التحميل بنجاح'
                        : 'Download successful'))
                : (widget.lang.currentLanguage == AppLanguage.kurdish
                    ? 'هەڵە لە داگرتندا'
                    : (widget.lang.currentLanguage == AppLanguage.arabic
                        ? 'فشل التحميل'
                        : 'Download failed')),
          ),
          backgroundColor: success ? Colors.green : Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  void _openBook() async {
    if (kIsWeb) {
      final url = widget.book.downloadUrl ?? widget.book.pdfUrl;
      if (url == null || url.isEmpty) return;
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }
    final stillThere = await DownloadService.isBookDownloaded(widget.book.id);
    if (!stillThere) {
      if (mounted) {
        setState(() => _isDownloaded = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.lang.currentLanguage == AppLanguage.kurdish
                  ? 'کتێبەکە نەدۆزرایەوە — دووبارە دایبگرەوە'
                  : (widget.lang.currentLanguage == AppLanguage.arabic
                      ? 'الكتاب غير موجود — أعد التحميل'
                      : 'Book not found — please download again'),
            ),
            backgroundColor: Colors.orange,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    final localPath = await DownloadService.getLocalBookPath(widget.book.id);
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PdfReaderScreen(
            book: widget.book,
            localPdfPath: localPath,
          ),
        ),
      ).then((_) => _checkDownloadStatus());
    }
  }

  @override
  Widget build(BuildContext context) {
    final surface = widget.isDark ? const Color(0xFF1E293B) : Colors.white;
    final border = widget.isDark
        ? Colors.white.withOpacity(0.08)
        : AppDesign.border;

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(AppDesign.radiusLg),
        border: Border.all(color: border),
        boxShadow: widget.isDark
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.35),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : AppDesign.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 5,
            child: GestureDetector(
              onTap: () {
                if (_isDownloaded) {
                  _openBook();
                } else if (!_isDownloading) {
                  _startDownload();
                }
              },
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    color: AppDesign.primary.withOpacity(widget.isDark ? 0.2 : 0.12),
                    child: widget.book.coverUrl != null &&
                            widget.book.coverUrl!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: widget.book.coverUrl!,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const Center(
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppDesign.primary,
                              ),
                            ),
                            errorWidget: (context, url, error) =>
                                _buildDefaultCover(),
                          )
                        : _buildDefaultCover(),
                  ),
                  // Soft bottom fade for readability of overlays
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 48,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.35),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_isDownloading)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withOpacity(0.55),
                        child: Center(
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16.0),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${(_progress * 100).toInt()}%',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: _progress,
                                    minHeight: 6,
                                    backgroundColor: Colors.white24,
                                    color: AppDesign.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Consumer<LibraryService>(
                      builder: (context, libraryService, child) {
                        final isFav =
                            libraryService.isFavorite(widget.book.id);
                        return GestureDetector(
                          onTap: () =>
                              libraryService.toggleFavorite(widget.book.id),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.45),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.15),
                              ),
                            ),
                            child: Icon(
                              isFav
                                  ? Icons.favorite
                                  : Icons.favorite_border_rounded,
                              color: isFav ? Colors.redAccent : Colors.white,
                              size: 17,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (!_isDownloaded && !_isDownloading)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppDesign.primary.withOpacity(0.9),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: AppDesign.primary.withOpacity(0.4),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.download_rounded,
                            color: Colors.white, size: 18),
                      ),
                    ),
                  if (_isDownloaded && !_isDownloading)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A).withOpacity(0.95),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_rounded,
                            color: Colors.white, size: 18),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.book.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: widget.lang.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: widget.isDark ? Colors.white : AppDesign.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.book.author,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: widget.lang.getTextStyle(
                      fontSize: 11,
                      color: widget.isDark
                          ? Colors.white60
                          : AppDesign.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 32,
                    child: ElevatedButton(
                      onPressed: () {
                        if (_isDownloaded) {
                          _openBook();
                        } else if (!_isDownloading) {
                          _startDownload();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        padding: EdgeInsets.zero,
                        elevation: 0,
                        backgroundColor: _isDownloaded
                            ? const Color(0xFF16A34A)
                            : AppDesign.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppDesign.radiusSm),
                        ),
                      ),
                      child: _isDownloading
                          ? const SizedBox(
                              height: 14,
                              width: 14,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              _isDownloaded
                                  ? (widget.lang.currentLanguage ==
                                          AppLanguage.kurdish
                                      ? 'خوێندنەوە'
                                      : (widget.lang.currentLanguage ==
                                              AppLanguage.arabic
                                          ? 'قراءة'
                                          : 'Read'))
                                  : (widget.lang.currentLanguage ==
                                          AppLanguage.kurdish
                                      ? 'داگرتن'
                                      : (widget.lang.currentLanguage ==
                                              AppLanguage.arabic
                                          ? 'تحميل'
                                          : 'Download')),
                              style: widget.lang.getTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultCover() {
    return Center(
      child: Icon(
        Icons.menu_book_rounded,
        size: 48,
        color: widget.isDark ? Colors.white24 : AppDesign.primary.withOpacity(0.35),
      ),
    );
  }
}
