import 'package:epub_reader/controllers/main_controller.dart';
import 'package:epub_reader/services/file_service.dart';
import 'package:epub_reader/views/library_view.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GetStorage.init();
  Get.put(MainController());
  // Inject FileService
  Get.lazyPut(() => FileService());

  runApp(GetMaterialApp(
    theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
    home: const LibraryView(), // Bạn có thể dùng LibraryView từ file trước
  ));
}
