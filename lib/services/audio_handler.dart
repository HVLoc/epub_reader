import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';

class MyAudioHandler extends BaseAudioHandler {
  final FlutterTts _tts = FlutterTts();
  final wordOffset = 0.obs;
  final readingProgress = 0.0.obs;

  /// Trạng thái tạm dừng — khác với stopped
  final isPaused = false.obs;

  VoidCallback? onChapterComplete;

  final List<String> _chunks = [];
  int _chunkIndex = 0;
  String _currentTitle = '';

  /// Flag ngăn _onChunkComplete advance khi đang pause
  bool _pauseInProgress = false;

  int _generation = 0;
  static const int _maxChunkSize = 500;

  MyAudioHandler() {
    _initTts();
  }

  void _initTts() async {
    await _tts.setLanguage("vi-VN");
    _tts.setCompletionHandler(_onChunkComplete);
    _tts.setProgressHandler((String text, int start, int end, String word) {
      wordOffset.value = start;
      if (_chunks.isNotEmpty) {
        final charsBefore =
            _chunks.take(_chunkIndex).fold<int>(0, (acc, c) => acc + c.length);
        final totalChars = _chunks.fold<int>(0, (acc, c) => acc + c.length);
        if (totalChars > 0) {
          readingProgress.value = (charsBefore + start) / totalChars;
        }
      }
    });
  }

  List<String> _splitIntoChunks(String text) {
    // BƯỚC 1: Tách theo các dòng mới (đoạn văn thực tế trong sách)
    final rawLines = text.split(RegExp(r'\n+'));
    final List<String> chunks = [];

    for (var line in rawLines) {
      line = line.trim();
      if (line.isEmpty) continue;

      // BƯỚC 2: Nếu đoạn văn ngắn hơn _maxChunkSize, thêm thẳng vào
      if (line.length <= _maxChunkSize) {
        chunks.add(line);
      } else {
        // BƯỚC 3: Nếu đoạn quá dài, mới áp dụng logic chia nhỏ của bạn
        int start = 0;
        while (start < line.length) {
          int end = (start + _maxChunkSize).clamp(0, line.length);
          if (end == line.length) {
            chunks.add(line.substring(start));
            break;
          }

          // Tìm điểm ngắt đẹp trong đoạn văn dài
          int breakPoint = -1;
          // Tìm dấu câu trong phạm vi 50% cuối của chunk
          for (int i = end - 1; i > start + _maxChunkSize ~/ 2; i--) {
            final c = line[i];
            if (c == '.' || c == '!' || c == '?' || c == ';' || c == ':') {
              breakPoint = i + 1;
              break;
            }
          }

          // Nếu không có dấu câu, tìm khoảng trắng
          if (breakPoint == -1) {
            for (int i = end - 1; i > start + _maxChunkSize ~/ 2; i--) {
              if (line[i] == ' ') {
                breakPoint = i + 1;
                break;
              }
            }
          }

          if (breakPoint == -1) breakPoint = end;

          chunks.add(line.substring(start, breakPoint).trim());
          start = breakPoint;
        }
      }
    }
    return chunks.where((c) => c.isNotEmpty).toList();
  }

  void _onChunkComplete() {
    // Nếu đang pause → không advance, chờ resume
    if (_pauseInProgress) return;

    final myGen = _generation;
    _chunkIndex++;

    if (_chunkIndex < _chunks.length) {
      debugPrint("📄 Chunk $_chunkIndex/${_chunks.length}");
      _tts.speak(_chunks[_chunkIndex]);
    } else {
      debugPrint("✅ Xong chương (gen $myGen)");
      playbackState.add(playbackState.value.copyWith(playing: false));
      if (myGen == _generation) {
        onChapterComplete?.call();
      }
    }
  }

  /// Bắt đầu đọc chương mới
  Future<void> startReading(String text, String title,
      {double startPercent = 0.0}) async {
    _pauseInProgress = false;
    isPaused.value = false;
    _generation++;
    _currentTitle = title;

    _chunks.clear();
    _chunks.addAll(_splitIntoChunks(text));

    if (_chunks.isEmpty) {
      onChapterComplete?.call();
      return;
    }

    // TÍNH TOÁN CHUNK BẮT ĐẦU
    _chunkIndex =
        (startPercent * _chunks.length).floor().clamp(0, _chunks.length - 1);

    // Cập nhật progress thực tế theo chunk đã chọn
    readingProgress.value = _chunkIndex / _chunks.length;

    mediaItem.add(MediaItem(
      id: 'epub_tts',
      title: title,
      album: 'Sách nói',
      // Thêm duration ước tính để control center hiển thị đẹp hơn
      duration: Duration(seconds: text.length ~/ 15),
    ));

    playbackState.add(playbackState.value.copyWith(
      playing: true,
      controls: [MediaControl.pause, MediaControl.stop],
    ));

    debugPrint(
        "🎯 Bắt đầu đọc từ chunk $_chunkIndex/${_chunks.length} (Percent: $startPercent)");
    await _tts.speak(_chunks[_chunkIndex]);
  }

  /// Tạm dừng — giữ nguyên _chunks và _chunkIndex để resume tiếp
  Future<void> pauseReading() async {
    if (_chunks.isEmpty) return;
    _pauseInProgress = true; // Ngăn _onChunkComplete advance
    isPaused.value = true;
    await _tts.stop();
    playbackState.add(playbackState.value.copyWith(playing: false));
    debugPrint("⏸ Paused tại chunk $_chunkIndex/${_chunks.length}");
  }

  /// Tiếp tục từ chunk đang dừng
  Future<void> resumeReading() async {
    if (_chunks.isEmpty || _chunkIndex >= _chunks.length) return;
    _pauseInProgress = false;
    isPaused.value = false;
    debugPrint("▶ Resume từ chunk $_chunkIndex/${_chunks.length}");
    mediaItem.add(
        MediaItem(id: 'epub_tts', title: _currentTitle, album: 'Sách nói'));
    playbackState.add(playbackState.value.copyWith(
      playing: true,
      controls: [MediaControl.pause, MediaControl.stop],
    ));
    await _tts.speak(_chunks[_chunkIndex]);
  }

  @override
  Future<void> pause() async => pauseReading();

  @override
  Future<void> stop() async {
    _pauseInProgress = false;
    isPaused.value = false;
    onChapterComplete = null;
    _generation++;
    _chunks.clear();
    await _tts.stop();
    playbackState.add(playbackState.value.copyWith(playing: false));
    await super.stop();
  }
}
