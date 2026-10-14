import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as parser;
import 'package:shared_preferences/shared_preferences.dart';

class DownloadService {
  static final Dio _dio = Dio();
  static const String _prefsKey = 'downloaded_book_ids';
  static bool _migrationDone = false;

  /// Persistent directory for user books (survives app restarts on Android).
  static Future<String> _getSaveDir() async {
    await _migrateLegacyFilesIfNeeded();
    final directory = await getApplicationDocumentsDirectory();
    final path = '${directory.path}/books_library';
    final dir = Directory(path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return path;
  }

  /// Move books from the old support-directory location into documents.
  static Future<void> _migrateLegacyFilesIfNeeded() async {
    if (_migrationDone || kIsWeb) return;
    _migrationDone = true;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final newDir = Directory('${docs.path}/books_library');
      if (!await newDir.exists()) {
        await newDir.create(recursive: true);
      }

      Directory? legacyDir;
      try {
        final support = await getApplicationSupportDirectory();
        legacyDir = Directory('${support.path}/books_library');
      } catch (_) {
        legacyDir = null;
      }

      if (legacyDir != null && await legacyDir.exists()) {
        await for (final entity in legacyDir.list()) {
          if (entity is File && entity.path.toLowerCase().endsWith('.pdf')) {
            final name = entity.uri.pathSegments.last;
            final dest = File('${newDir.path}/$name');
            if (!await dest.exists()) {
              await entity.copy(dest.path);
            }
            try {
              await entity.delete();
            } catch (_) {}
          }
        }
      }

      // Rebuild prefs from whatever PDFs we now have on disk.
      await _syncPrefsFromDisk(newDir);
    } catch (e) {
      debugPrint('Book library migration error: $e');
    }
  }

  static Future<void> _syncPrefsFromDisk(Directory dir) async {
    try {
      final ids = <String>{};
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File && entity.path.toLowerCase().endsWith('.pdf')) {
            final name = entity.uri.pathSegments.last;
            if (await entity.length() > 0) {
              ids.add(name.replaceAll(RegExp(r'\.pdf$', caseSensitive: false), ''));
            }
          }
        }
      }
      final prefs = await SharedPreferences.getInstance();
      final existing = prefs.getStringList(_prefsKey) ?? [];
      ids.addAll(existing);
      await prefs.setStringList(_prefsKey, ids.toList());
    } catch (e) {
      debugPrint('Error syncing download prefs: $e');
    }
  }

  static Future<void> _addToPrefs(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_prefsKey) ?? [];
    if (!ids.contains(bookId)) {
      ids.add(bookId);
      await prefs.setStringList(_prefsKey, ids);
    }
  }

  static Future<void> _removeFromPrefs(String bookId) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = prefs.getStringList(_prefsKey) ?? [];
    ids.remove(bookId);
    await prefs.setStringList(_prefsKey, ids);
  }

  /// Exact local file path for a book ID.
  static Future<String> getLocalBookPath(String bookId) async {
    final saveDir = await _getSaveDir();
    return '$saveDir/$bookId.pdf';
  }

  /// True if the book exists offline (file + prefs, with disk fallback).
  static Future<bool> isBookDownloaded(String bookId) async {
    try {
      if (kIsWeb) return false;
      await _migrateLegacyFilesIfNeeded();

      final filePath = await getLocalBookPath(bookId);
      final file = File(filePath);
      final onDisk = await file.exists() && await file.length() > 0;

      final prefs = await SharedPreferences.getInstance();
      final ids = prefs.getStringList(_prefsKey) ?? [];

      if (onDisk) {
        if (!ids.contains(bookId)) await _addToPrefs(bookId);
        return true;
      }

      // Prefs said downloaded but file missing — clean up stale entry.
      if (ids.contains(bookId)) {
        await _removeFromPrefs(bookId);
      }
      return false;
    } catch (e) {
      debugPrint('Error checking download status: $e');
      return false;
    }
  }

  /// Delete book from device and prefs.
  static Future<void> deleteBookOffline(String bookId) async {
    try {
      final filePath = await getLocalBookPath(bookId);
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
      await _removeFromPrefs(bookId);
    } catch (e) {
      debugPrint('Error deleting local book: $e');
    }
  }

  /// Scrape mediafire page to extract the direct PDF link.
  static Future<String> getDirectMediafireLink(String url) async {
    if (!url.toLowerCase().contains('mediafire.com')) return url;
    try {
      debugPrint('Scraping Mediafire link: $url');
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        var document = parser.parse(response.body);
        var dlButton = document.getElementById('downloadButton');
        if (dlButton != null) {
          String? directLink = dlButton.attributes['href'];
          if (directLink != null && directLink.isNotEmpty) {
            debugPrint('Found direct link: $directLink');
            return directLink;
          }
        }
      }
    } catch (e) {
      debugPrint('Error resolving MediaFire direct link: $e');
    }
    return url;
  }

  static Future<bool> _verifyPdf(File file) async {
    if (!await file.exists() || await file.length() < 100) return false;
    final raf = await file.open(mode: FileMode.read);
    try {
      final bytes = await raf.read(4);
      return String.fromCharCodes(bytes) == '%PDF';
    } finally {
      await raf.close();
    }
  }

  /// Download the book to a temp file, verify `%PDF`, then atomically replace.
  static Future<bool> downloadBook({
    required String downloadUrl,
    required String bookId,
    required Function(double progress) onProgress,
  }) async {
    String partPath = '';
    try {
      String directLink = await getDirectMediafireLink(downloadUrl);

      if (!directLink.contains('%') && directLink.contains(' ')) {
        directLink = Uri.encodeFull(directLink);
      }

      final savePath = await getLocalBookPath(bookId);
      partPath = '$savePath.part';
      final partFile = File(partPath);
      if (await partFile.exists()) {
        await partFile.delete();
      }

      final headers = <String, dynamic>{
        'Accept': 'application/pdf,*/*',
        'User-Agent':
            'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 Chrome/120.0.0.0 Mobile Safari/537.36',
      };

      await _dio.download(
        directLink,
        partPath,
        options: Options(
          followRedirects: true,
          responseType: ResponseType.bytes,
          headers: headers,
          validateStatus: (status) => status != null && status < 400,
        ),
        onReceiveProgress: (received, total) {
          if (total != -1 && total > 0) {
            onProgress((received / total).clamp(0.0, 1.0));
          } else if (received > 0) {
            onProgress(0.5);
          }
        },
      );

      final saved = File(partPath);
      if (!await _verifyPdf(saved)) {
        debugPrint('Invalid PDF downloaded for $bookId');
        if (await saved.exists()) await saved.delete();
        await _removeFromPrefs(bookId);
        return false;
      }

      final finalFile = File(savePath);
      if (await finalFile.exists()) await finalFile.delete();
      await saved.rename(savePath);

      await _addToPrefs(bookId);
      onProgress(1.0);
      return true;
    } catch (e) {
      debugPrint('Error downloading book: $e');
      if (partPath.isNotEmpty) {
        final f = File(partPath);
        if (await f.exists()) {
          try {
            await f.delete();
          } catch (_) {}
        }
      }
      return false;
    }
  }
}
