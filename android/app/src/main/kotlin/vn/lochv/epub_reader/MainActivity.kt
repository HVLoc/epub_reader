package vn.lochv.epub_reader

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.android.FlutterActivity

// Thay đổi từ FlutterActivity() sang AudioServiceActivity()
class MainActivity: AudioServiceActivity() {
}