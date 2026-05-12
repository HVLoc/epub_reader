import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/library_controller.dart';
import 'reader_view.dart';

class LibraryView extends StatelessWidget {
  const LibraryView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(LibraryController());

    return Scaffold(
      appBar: AppBar(
        title: const Text("Thư viện sách EPUB"),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh), onPressed: controller.scanBooks),
          IconButton(
            icon: const Icon(Icons.folder),
            onPressed: () => controller.pickAndAddBook(), // Thêm sách thủ công
          ),
        ],
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.books.isEmpty) {
          return const Center(child: Text("Không tìm thấy file nào"));
        }
        return ListView.builder(
          itemCount: controller.books.length,
          itemBuilder: (context, index) {
            final book = controller.books[index];
            return ListTile(
              leading: const Icon(Icons.book),
              title: Text(book.name),
              onTap: () => Get.to(() => ReaderView(book: book)),
            );
          },
        );
      }),
    );
  }
}
