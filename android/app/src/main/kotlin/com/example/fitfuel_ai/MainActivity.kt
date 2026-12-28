package com.example.fitfuel_ai

import android.media.AudioAttributes
import android.media.MediaPlayer
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var sfxPlayer: MediaPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "calfit/sfx")
            .setMethodCallHandler { call, result ->
                if (call.method == "playAsset") {
                    val assetPath = call.argument<String>("asset")
                    if (assetPath != null) {
                        playAsset(assetPath)
                    }
                    result.success(true)
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun playAsset(assetPath: String) {
        try {
            val lookupKey = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(assetPath)
            val afd = assets.openFd(lookupKey)
            sfxPlayer?.release()
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            player.setOnCompletionListener { it.release() }
            player.prepare()
            player.start()
            sfxPlayer = player
        } catch (_: Exception) {
            // Silently ignore audio errors
        }
    }

    override fun onDestroy() {
        sfxPlayer?.release()
        sfxPlayer = null
        super.onDestroy()
    }
}
