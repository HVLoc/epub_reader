import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:epub_view/epub_view.dart';
import '../controllers/main_controller.dart';
import '../models/book_model.dart';

class ReaderView extends StatefulWidget {
  final BookModel book;
  const ReaderView({super.key, required this.book});

  @override
  State<ReaderView> createState() => _ReaderViewState();
}

class _ReaderViewState extends State<ReaderView> {
  late EpubController _epubController;
  final mainCtrl = Get.find<MainController>();

  bool _isTtsActive = false;
  List<EpubChapter> _allChapters = [];
  int _ttsChapterIndex = 0;
  int _estimatedParagraphCount = 20;

  double startPercent = 0.0;

  @override
  void initState() {
    super.initState();
    _epubController = EpubController(
      document: EpubDocument.openFile(File(widget.book.path)),
      epubCfi: widget.book.lastCfi > 0
          ? "epubcfi(/6/${widget.book.lastCfi * 2}!)"
          : null,
    );

    _epubController.document.then((book) {
      if (mounted) {
        _allChapters = _flattenChapters(book.Chapters ?? []);
        debugPrint("📚 Loaded ${_allChapters.length} chapters");
      }
    });

    mainCtrl.audioHandler.onChapterComplete = _onTtsChapterComplete;

    debounce(
      mainCtrl.audioHandler.readingProgress,
      _onReadingProgressChanged,
      time: const Duration(milliseconds: 600),
    );
  }

  List<EpubChapter> _flattenChapters(List<EpubChapter> chapters) {
    final result = <EpubChapter>[];
    for (final ch in chapters) {
      result.add(ch);
      for (final sub in ch.SubChapters ?? []) {
        result.add(sub);
      }
    }
    return result;
  }

  void _onReadingProgressChanged(double progress) {
    if (!_isTtsActive || !mounted) return;
    final chapterSpine = (_ttsChapterIndex + 1) * 2;
    final paraIdx = (progress * _estimatedParagraphCount * 2).toInt();
    if (paraIdx < 2) return;
    try {
      _epubController.gotoEpubCfi("epubcfi(/6/$chapterSpine!/4/$paraIdx)");
    } catch (_) {}
  }

  Future<void> _readChapterAtIndex(int index,
      {double startPercent = 0.0}) async {
    if (!_isTtsActive || !mounted) return;

    while (index < _allChapters.length) {
      final html = _allChapters[index].HtmlContent ?? "";
      if (html.trim().length >= 10) break;
      index++;
    }

    if (index >= _allChapters.length) {
      _handleEndOfBook();
      return;
    }

    _ttsChapterIndex = index;
    final chapter = _allChapters[index];
    final title = chapter.Title?.trim() ?? widget.book.name;
    final html = chapter.HtmlContent ?? "";

    _estimatedParagraphCount =
        RegExp(r'<p[\s>]', caseSensitive: false).allMatches(html).length;
    if (_estimatedParagraphCount < 5) _estimatedParagraphCount = 20;

    // Truyền startPercent vào controller
    final started =
        await mainCtrl.startReading(html, title, startPercent: startPercent);

    if (!started && _isTtsActive && mounted) {
      _readChapterAtIndex(
          index + 1); // Nếu skip chương thì chương sau đọc từ đầu (percent = 0)
    }
  }

  void _onTtsChapterComplete() {
    if (!_isTtsActive || !mounted) return;
    _readChapterAtIndex(_ttsChapterIndex + 1);
  }

  void _handleEndOfBook() {
    if (!mounted) return;
    setState(() => _isTtsActive = false);
    mainCtrl.stopReading();
    Get.snackbar("🎉 Đã đọc xong!", "Bạn đã hoàn thành cuốn sách.");
  }

  void _togglePlayStop() {
    if (mainCtrl.isReading.value || mainCtrl.audioHandler.isPaused.value) {
      setState(() => _isTtsActive = false);
      mainCtrl.stopReading();
    } else {
      if (_allChapters.isEmpty) return;

      // 1. Lấy CFI tại vị trí hiện tại của màn hình
      final String? currentCfi = _epubController.generateEpubCfi();
      double startPercent = 0.0;

      if (currentCfi != null) {
        // Phân tích CFI để lấy Paragraph Index
        // Ví dụ: epubcfi(/6/4!/4/12) -> lấy số 12
        final match = RegExp(r'\/4\/(\d+)').firstMatch(currentCfi);
        if (match != null) {
          int paraIndex = int.parse(match.group(1)!);
          // Ước tính phần trăm: paraIndex thường nhảy cách 2 (2, 4, 6...)
          // ta chia cho (tổng số đoạn văn * 2)
          startPercent =
              (paraIndex / (_estimatedParagraphCount * 2)).clamp(0.0, 1.0);
        }
      }

      final currentNum = _epubController.currentValue?.chapterNumber ?? 1;
      final startIndex = (currentNum - 1).clamp(0, _allChapters.length - 1);

      setState(() => _isTtsActive = true);
      mainCtrl.audioHandler.onChapterComplete = _onTtsChapterComplete;

      // 2. Bắt đầu đọc từ vị trí startPercent
      _readChapterAtIndex(startIndex, startPercent: startPercent);
    }
  }

  /// Nút Tạm dừng/Tiếp tục
  void _togglePauseResume() {
    if (mainCtrl.audioHandler.isPaused.value) {
      mainCtrl.audioHandler.resumeReading();
    } else {
      mainCtrl.audioHandler.pauseReading();
    }
  }

  @override
  void dispose() {
    mainCtrl.audioHandler.onChapterComplete = null;
    mainCtrl.stopReading();
    _epubController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: EpubViewActualChapter(
          controller: _epubController,
          builder: (chapterValue) => Text(
            chapterValue?.chapter?.Title?.trim() ?? widget.book.name,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        actions: [
          Obx(() {
            final isReading = mainCtrl.isReading.value; // Đang chạy tts thực tế
            final isPaused =
                mainCtrl.audioHandler.isPaused.value; // Trạng thái pause

            // Nếu không đọc và không pause -> Chỉ hiện nút Play
            if (!isReading && !isPaused) {
              return IconButton(
                icon: const Icon(Icons.play_circle_fill, size: 32),
                onPressed: _togglePlayStop,
              );
            }

            // Nếu đang đọc hoặc đang pause -> Hiện 2 nút: Pause/Resume và Stop
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(
                    isPaused ? Icons.play_arrow : Icons.pause,
                    color: Colors.blueAccent,
                  ),
                  onPressed: _togglePauseResume,
                ),
                IconButton(
                  icon: const Icon(Icons.stop_circle,
                      color: Colors.redAccent, size: 32),
                  onPressed: _togglePlayStop,
                ),
              ],
            );
          }),
        ],
      ),
      body: Column(
        children: [
          // Hiển thị thanh tiến trình đọc chương
          Obx(() => mainCtrl.isReading.value ||
                  mainCtrl.audioHandler.isPaused.value
              ? LinearProgressIndicator(
                  value: mainCtrl.audioHandler.readingProgress.value,
                  backgroundColor: Colors.grey[200],
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                  minHeight: 2,
                )
              : const SizedBox.shrink()),
          Expanded(
            child: EpubView(
              controller: _epubController,
              onChapterChanged: (value) {
                if (value == null) return;
                mainCtrl.updateProgress(widget.book.path, value.chapterNumber);

                if (!_isTtsActive) return;

                final newIndex = value.chapterNumber - 1;
                if (newIndex != _ttsChapterIndex) {
                  mainCtrl.stopReading().then((_) {
                    if (_isTtsActive && mounted) {
                      mainCtrl.audioHandler.onChapterComplete =
                          _onTtsChapterComplete;
                      _readChapterAtIndex(newIndex);
                    }
                  });
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
