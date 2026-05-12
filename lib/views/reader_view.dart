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

  @override
  void initState() {
    super.initState();

    _epubController = EpubController(
      document: EpubDocument.openFile(File(widget.book.path)),
      // Sử dụng CFI chính xác để nhảy đến vị trí cũ
      epubCfi: widget.book.lastCfi > 0
          ? "epubcfi(/6/${widget.book.lastCfi * 2}!)" // Nhân 2 vì cấu trúc CFI của epub thường nhảy theo bước 2
          : null,
    );

    // Lắng nghe sự thay đổi vị trí từ đang đọc từ TTS
    // Sử dụng debounce để tránh việc cuộn quá dồn dập gây giật lag
    debounce(mainCtrl.audioHandler.wordOffset, (int offset) {
      _handleAutoScroll(offset);
    }, time: const Duration(milliseconds: 500));
  }

  void _handleAutoScroll(int offset) {
    if (!mainCtrl.isReading.value || offset <= 0) return;

    try {
      final currentChapter = _epubController.currentValue?.chapter;
      if (currentChapter == null) return;

      // Logic cuộn nâng cao:
      // Vì chúng ta không thể highlight từng từ trong EpubView mặc định,
      // ta sẽ tính toán tỷ lệ % của đoạn văn bản đã đọc trong tổng số ký tự của chương.

      String plainText = mainCtrl.audioHandler.wordOffset.toString();
      if (plainText.isEmpty) return;

      double progress = offset / plainText.length;

      // Nếu đã đọc quá 90% chương, có thể chuẩn bị cuộn sang chương mới hoặc dừng
      if (progress > 0.95) return;

      // Thực hiện cuộn tương đối:
      // Một số phiên bản epub_view hỗ trợ scrollTo qua ScrollController ngầm.
      // Nếu không, ta sử dụng gotoEpubCfi để nhảy đến vị trí tương đối trong chương.

      // Cách tiếp cận thực tế nhất: Nhảy đến đoạn (paragraph) tương đối
      // CFI cấu trúc: /6/chương_index*2!/4/đoạn_index*2
      int chapterFactor =
          (_epubController.currentValue?.chapterNumber ?? 1) * 2;

      // Giả sử trung bình một chương có 20-50 đoạn văn, ta nhảy dựa trên % tiến độ
      int estimatedParagraph = (progress * 40).toInt() * 2;
      if (estimatedParagraph < 2) estimatedParagraph = 2;

      _epubController
          .gotoEpubCfi("epubcfi(/6/$chapterFactor!/4/$estimatedParagraph)");
    } catch (e) {
      debugPrint("Lỗi cuộn tự động: $e");
    }
  }

  @override
  void dispose() {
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
          Obx(() => IconButton(
                icon: Icon(
                  mainCtrl.isReading.value
                      ? Icons.stop_circle
                      : Icons.play_circle_fill,
                  color: mainCtrl.isReading.value ? Colors.redAccent : null,
                  size: 32,
                ),
                // Trong ReaderView - nút IconButton
                onPressed: () {
                  // Lấy giá trị hiện tại của chương đang hiển thị trên màn hình
                  final currentChapter = _epubController.currentValue?.chapter;

                  if (currentChapter != null) {
                    // Truyền HtmlContent của ĐÚNG chương hiện tại
                    mainCtrl.toggleTts(
                        currentChapter.HtmlContent ?? "", widget.book.name);
                  } else {
                    Get.snackbar("Lỗi", "Chưa tải xong nội dung sách");
                  }
                },
              )),
        ],
      ),
      body: EpubView(
        controller: _epubController,
        onChapterChanged: (value) {
          if (value != null) {
            // Cập nhật vị trí chương vào cơ sở dữ liệu
            mainCtrl.updateProgress(widget.book.path, value.chapterNumber);

            // Nếu đang đọc TTS mà chuyển chương, ta nên dừng hoặc reset text
            if (mainCtrl.isReading.value) {
              // Tùy chọn: Tự động đọc tiếp chương mới hoặc dừng lại
              // mainCtrl.toggleTts(value.chapter?.HtmlContent ?? "", widget.book.name);
            }
          }
        },
        builders: EpubViewBuilders<DefaultBuilderOptions>(
          options: const DefaultBuilderOptions(),
          chapterDividerBuilder: (_) => const Divider(height: 1),
        ),
      ),
    );
  }
}
