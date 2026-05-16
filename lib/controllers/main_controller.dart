import 'package:audio_service/audio_service.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:html/parser.dart';
import 'package:epub_view/epub_view.dart'; // Thêm import này
import 'dart:async';

import '../models/book_model.dart';
import '../services/audio_handler.dart';

class MainController extends GetxController {
  final _storage = GetStorage();
  var books = <BookModel>[].obs;
  var isLoading = false.obs;
  var isReading = false.obs;

  String lastReadPlainText = "";
  late MyAudioHandler audioHandler;

  // Thêm biến để giữ reference tới controller của màn hình Reader
  EpubController? currentEpubController;

  @override
  void onInit() async {
    super.onInit();
    audioHandler = await AudioService.init(
      builder: () => MyAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'vn.lochv.epub_reader.channel.audio',
        androidNotificationChannelName: 'Epub Reader Audio Service',
        androidStopForegroundOnPause: true,
      ),
    );

    audioHandler.playbackState
        .listen((state) => isReading.value = state.playing);

    loadSavedBooks();

    // Thiết lập lắng nghe tiến độ để cuộn trang
    _setupScrollListener();
  }

  void _setupScrollListener() {
    // Sử dụng debounce để tránh việc cuộn quá dồn dập (giật lag UI)
    // Cứ mỗi 500ms sẽ kiểm tra và cuộn 1 lần dựa trên progress
    debounce(audioHandler.readingProgress, (double progress) {
      if (currentEpubController != null && isReading.value && progress > 0) {
        _jumpToProgress(progress);
      }
    }, time: const Duration(milliseconds: 500));
  }

  void _jumpToProgress(double progress) {
    try {
      final chapterNumber =
          currentEpubController!.currentValue?.chapterNumber ?? 1;

      // Tính toán paragraph index ước tính dựa trên progress (0.0 -> 1.0)
      // Một chương thường được chia thành nhiều node /4/2, /4/4...
      // Chúng ta nhân progress với một hệ số (ví dụ 100) để tìm vị trí tương đối
      int estimateNode = (progress * 100).toInt() * 2;
      if (estimateNode < 2) estimateNode = 2;

      // Tạo CFI giả lập để nhảy đến vị trí tương ứng trong chương
      final cfi = 'epubcfi(/6/${chapterNumber * 2}!/4/$estimateNode)';

      currentEpubController!.gotoEpubCfi(cfi);
    } catch (e) {
      print("Lỗi tự động cuộn: $e");
    }
  }

  // --- Các hàm cũ giữ nguyên ---

  void loadSavedBooks() {
    List? stored = _storage.read<List>('books');
    if (stored != null) {
      books.value = stored.map((e) => BookModel.fromJson(e)).toList();
    }
  }

  void updateProgress(String path, int index) {
    int bookIndex = books.indexWhere((element) => element.path == path);
    if (bookIndex != -1) {
      books[bookIndex].lastCfi = index;
      _storage.write('books', books.map((e) => e.toJson()).toList());
    }
  }

  String extractText(String html) {
    final cleaned =
        html.replaceFirst(RegExp(r'<\?xml[^?]*\?>', caseSensitive: false), '');
    final document = parse(cleaned);
    document
        .querySelectorAll('nav, header, footer, script, style')
        .forEach((el) => el.remove());
    String text = document.body?.text ?? document.documentElement?.text ?? "";
    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  Future<bool> startReading(String html, String title,
      {double startPercent = 0.0}) async {
    if (html.trim().isEmpty) return false;

    final plainText = extractText(html);
    if (plainText.length < 10) return false;

    lastReadPlainText = plainText;

    // Truyền startPercent xuống Handler
    await audioHandler.startReading(plainText, title,
        startPercent: startPercent);
    return true;
  }

  Future<void> stopReading() async {
    await audioHandler.stop();
  }
}
