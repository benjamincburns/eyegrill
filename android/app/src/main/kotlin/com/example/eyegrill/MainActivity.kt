package com.example.eyegrill

import android.media.RingtoneManager
import android.media.Ringtone
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.eyegrill/ringtones"
    private var previewRingtone: Ringtone? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAlarmSounds" -> {
                    result.success(getAlarmSounds())
                }
                "copyRingtoneToFile" -> {
                    val uriString = call.argument<String>("uri")
                    val filename = call.argument<String>("filename")
                    if (uriString != null && filename != null) {
                        val path = copyRingtoneToFile(uriString, filename)
                        result.success(path)
                    } else {
                        result.error("INVALID_ARGS", "uri and filename are required", null)
                    }
                }
                "previewSound" -> {
                    val uriString = call.argument<String>("uri")
                    if (uriString != null) {
                        previewSound(uriString)
                        result.success(null)
                    } else {
                        result.error("INVALID_ARGS", "uri is required", null)
                    }
                }
                "stopPreview" -> {
                    stopPreview()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun getAlarmSounds(): List<Map<String, String>> {
        val sounds = mutableListOf<Map<String, String>>()

        // Add a "Device Default" entry
        val defaultUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        sounds.add(mapOf(
            "title" to "Device Default",
            "uri" to (defaultUri?.toString() ?: "")
        ))

        // Enumerate all alarm sounds
        val manager = RingtoneManager(this)
        manager.setType(RingtoneManager.TYPE_ALARM)
        val cursor = manager.cursor

        while (cursor.moveToNext()) {
            val title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX)
            val uri = manager.getRingtoneUri(cursor.position).toString()
            // Skip if it's the same as the default we already added
            if (uri == defaultUri?.toString()) continue
            sounds.add(mapOf(
                "title" to title,
                "uri" to uri
            ))
        }

        return sounds
    }

    private fun copyRingtoneToFile(uriString: String, filename: String): String? {
        return try {
            val uri = Uri.parse(uriString)
            val inputStream = contentResolver.openInputStream(uri) ?: return null
            val outputDir = File(filesDir, "alarm_sounds")
            if (!outputDir.exists()) outputDir.mkdirs()
            val outputFile = File(outputDir, filename)
            FileOutputStream(outputFile).use { output ->
                inputStream.copyTo(output)
            }
            inputStream.close()
            outputFile.absolutePath
        } catch (e: Exception) {
            e.printStackTrace()
            null
        }
    }

    private fun previewSound(uriString: String) {
        stopPreview()
        try {
            val uri = Uri.parse(uriString)
            previewRingtone = RingtoneManager.getRingtone(this, uri)
            previewRingtone?.play()
        } catch (e: Exception) {
            e.printStackTrace()
        }
    }

    private fun stopPreview() {
        previewRingtone?.stop()
        previewRingtone = null
    }
}
