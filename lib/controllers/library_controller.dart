import 'dart:io';
import 'package:epub_reader/models/book_model.dart';
import 'package:file_picker/file_picker.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path_provider/path_provider.dart';
import '../services/file_service.dart';
import 'package:path/path.dart' as p;

class LibraryController extends GetxController {
  final FileService _fileService = Get.find<FileService>();

  var booksFile = <File>[].obs;
  var isLoading = false.obs;

  var books = <BookModel>[].obs;
  final _storage = GetStorage();
  @override
  void onInit() {
    super.onInit();
    scanBooks();
  }

  void scanBooks() async {
    isLoading.value = true;
    booksFile.value = await _fileService.scanEpubs();
    List? stored = _storage.read<List>('books');
    if (stored != null) {
      books.value = stored.map((e) => BookModel.fromJson(e)).toList();
    }
    isLoading.value = false;
  }

  Future<void> pickAndAddBook() async {
    FilePickerResult? result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['epub'],
    );

    if (result?.files.single.path != null) {
      File tempFile = File(result!.files.single.path!);

      // 1. Lấy thư mục lưu trữ vĩnh viễn của App
      final appDir = await getApplicationDocumentsDirectory();
      final fileName = p.basename(tempFile.path);
      final permanentPath = p.join(appDir.path, fileName);

      // 2. Copy file từ Cache sang thư mục vĩnh viễn
      File finalFile = await tempFile.copy(permanentPath);

      // 3. Lưu vào danh sách với đường dẫn vĩnh viễn
      String path = finalFile.path;
      if (!books.any((b) => b.path == path)) {
        books.add(BookModel(path: path, name: fileName));
        _storage.write('books', books.map((e) => e.toJson()).toList());
      }
    }
  }
}
