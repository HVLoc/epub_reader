import 'package:audio_service/audio_service.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:get/get.dart';

class MyAudioHandler extends BaseAudioHandler {
  final FlutterTts _tts = FlutterTts();
  // Tạo một Stream để gửi vị trí từ đang đọc về UI
  final wordOffset = 0.obs;

  MyAudioHandler() {
    _initTts();
  }

  void _initTts() async {
    await _tts.setLanguage("vi-VN");
    _tts.setCompletionHandler(() {
      playbackState.add(playbackState.value.copyWith(playing: false));
    });
    // Bắt sự kiện khi TTS đọc đến một từ cụ thể
    _tts.setProgressHandler((String text, int start, int end, String word) {
      // start: vị trí bắt đầu của từ trong chuỗi text
      wordOffset.value = start;
    });
  }

  Future<void> startRead(String text, String title) async {
    mediaItem.add(MediaItem(id: 'epub_tts', title: title, album: 'Sách nói'));
    playbackState.add(playbackState.value.copyWith(
      playing: true,
      controls: [MediaControl.pause, MediaControl.stop],
    ));
    await _tts.speak(text);
  }

  @override
  Future<void> pause() async {
    await _tts.stop();
    playbackState.add(playbackState.value.copyWith(playing: false));
  }

  @override
  Future<void> stop() async {
    await _tts.stop();
    playbackState.add(playbackState.value.copyWith(playing: false));
    await super.stop();
  }
}
