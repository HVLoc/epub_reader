import 'package:audio_service/audio_service.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:html/parser.dart';

import '../models/book_model.dart';
import '../services/audio_handler.dart';

class MainController extends GetxController {
  final _storage = GetStorage();
  var books = <BookModel>[].obs;
  var isLoading = false.obs;
  var isReading = false.obs;

  String lastReadPlainText = "";
  late MyAudioHandler audioHandler;

  @override
  void onInit() async {
    super.onInit();
    audioHandler = await AudioService.init(
      builder: () => MyAudioHandler(),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'vn.lochv.epub_reader.channel.audio',
        androidNotificationChannelName: 'Epub Reader Audio Service',
        androidStopForegroundOnPause:
            true, // Quan trọng để tránh lỗi treo service
      ),
    );

    audioHandler.playbackState
        .listen((state) => isReading.value = state.playing);
    loadSavedBooks();
  }

  void loadSavedBooks() {
    List? stored = _storage.read<List>('books');
    if (stored != null) {
      books.value = stored.map((e) => BookModel.fromJson(e)).toList();
    }
  }

  void updateProgress(String path, int index) {
    // Tìm kiếm index thay vì lấy trực tiếp element để tránh lỗi "No element"
    int bookIndex = books.indexWhere((element) => element.path == path);

    if (bookIndex != -1) {
      books[bookIndex].lastCfi = index;
      _storage.write('books', books.map((e) => e.toJson()).toList());
    } else {
      print("Không tìm thấy sách với đường dẫn: $path");
      // Có thể xử lý thêm: ví dụ yêu cầu người dùng chọn lại file nếu đường dẫn cache đã mất
    }
  }

// Trong MainController
  void toggleTts(String html, String title) {
    if (isReading.value) {
      audioHandler.pause();
    } else {
      if (html.isEmpty) {
        Get.snackbar("Thông báo", "Không tìm thấy nội dung để đọc");
        return;
      }

      // 1. Phân tách HTML và trích xuất văn bản
      final document = parse(html);

      // 2. Loại bỏ các thẻ không mong muốn như <nav>, <header>, <footer> nếu có
      document
          .querySelectorAll('nav, header, footer, script, style')
          .forEach((el) => el.remove());

      // 3. Lấy văn bản thuần túy
      String plainText = document.body?.text ?? "";

      // Làm sạch khoảng trắng thừa
      plainText = plainText.replaceAll(RegExp(r'\s+'), ' ').trim();

      if (plainText.length < 10) {
        // Nếu quá ngắn, có thể là mục lục hoặc trang trắng
        Get.snackbar("Thông báo", "Nội dung chương này quá ngắn hoặc trống");
        return;
      }

      // Lưu lại để ReaderView có thể dùng tính toán cuộn
      lastReadPlainText = plainText;

      audioHandler.startRead(plainText, title);
    }
  }
}
