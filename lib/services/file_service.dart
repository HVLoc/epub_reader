import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:get/get.dart';

class FileService extends GetxService {
  Future<List<File>> scanEpubs() async {
    List<File> epubFiles = [];
    bool permissionGranted = await _requestPermission();
    if (!permissionGranted) return [];

    // Danh sách các thư mục ưu tiên quét
    List<String> pathsToScan = [
      '/storage/emulated/0/Download',
      '/storage/emulated/0/Documents',
      '/storage/emulated/0/Books',
    ];

    for (String path in pathsToScan) {
      Directory dir = Directory(path);
      if (await dir.exists()) {
        try {
          // Quét không đệ quy (recursive: false) để nhanh hơn,
          // hoặc true nếu bạn để sách trong thư mục con
          await for (var entity
              in dir.list(recursive: true, followLinks: false)) {
            if (entity is File && entity.path.toLowerCase().endsWith('.epub')) {
              epubFiles.add(entity);
            }
          }
        } catch (e) {
          print("Bỏ qua thư mục do lỗi: $e");
        }
      }
    }
    return epubFiles;
  }

  Future<bool> _requestPermission() async {
    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      if (androidInfo.version.sdkInt >= 33) {
        // Android 13 trở lên dùng quyền media
        return await Permission.audio.request().isGranted ||
            await Permission.photos.request().isGranted;
      } else {
        return await Permission.storage.request().isGranted;
      }
    }
    return await Permission.storage.request().isGranted;
  }
}
