package io.github.ajay99511.chronos_planner

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

/**
 * The Flutter activity, plus the one native job Dart cannot do: choosing the
 * sound reminders notify with (ADR 0013, amendment 2026-12-23).
 *
 * A notification's sound is played by the system, not the app, so it has to
 * be an address the system can read. Two ways to get one, over the
 * `chronos/sounds` channel:
 *
 * - `pickSystemSound` opens Android's own sound picker for notification
 *   sounds and returns the picked one's `content://` address and title.
 * - `importSound` copies an audio file the user picked into the phone's
 *   Notifications folder (MediaStore, Android 10+), so it becomes a phone
 *   sound with an address the system can read; a file in the app's private
 *   storage could not be played by the system.
 *
 * Not covered by `flutter test`; verify on a device.
 */
class MainActivity : FlutterActivity() {
    /** The Dart call waiting for the sound picker to close. */
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickSystemSound" ->
                        pickSystemSound(call.argument<String>("current"), result)
                    "importSound" -> {
                        val path = call.argument<String>("path")
                        val name = call.argument<String>("name")
                        if (path == null || name == null) {
                            result.error("BAD_ARGS", "path and name are required", null)
                        } else {
                            importSound(path, name, result)
                        }
                    }
                    "canImport" ->
                        result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
                    else -> result.notImplemented()
                }
            }
    }

    private fun pickSystemSound(current: String?, result: MethodChannel.Result) {
        if (pendingPick != null) {
            result.error("BUSY", "The sound picker is already open", null)
            return
        }
        val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
            putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, false)
            putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
            putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "Reminder sound")
            if (current != null) {
                putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(current))
            }
        }
        pendingPick = result
        try {
            startActivityForResult(intent, PICK_SOUND)
        } catch (e: ActivityNotFoundException) {
            pendingPick = null
            result.error("NO_PICKER", "This phone has no sound picker", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_SOUND) return
        val result = pendingPick ?: return
        pendingPick = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            return
        }
        val uri: Uri? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        }
        if (uri == null) {
            result.success(null)
            return
        }
        result.success(mapOf("uri" to uri.toString(), "title" to titleOf(uri)))
    }

    private fun titleOf(uri: Uri): String =
        try {
            RingtoneManager.getRingtone(this, uri)?.getTitle(this) ?: "Phone sound"
        } catch (e: Exception) {
            "Phone sound"
        }

    /** Copies [path] into Notifications/Chronos, off the main thread. */
    private fun importSound(path: String, name: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("UNSUPPORTED", "Needs Android 10 or newer", null)
            return
        }
        Thread {
            try {
                val uri = copyIntoNotifications(File(path), name)
                runOnUiThread {
                    result.success(
                        mapOf("uri" to uri.toString(), "title" to name.substringBeforeLast('.')),
                    )
                }
            } catch (e: Exception) {
                runOnUiThread { result.error("IMPORT_FAILED", e.message, null) }
            }
        }.start()
    }

    @androidx.annotation.RequiresApi(Build.VERSION_CODES.Q)
    private fun copyIntoNotifications(source: File, name: String): Uri {
        if (!source.isFile) throw IOException("The file could not be read")
        val mime = MimeTypeMap.getSingleton()
            .getMimeTypeFromExtension(source.extension.lowercase()) ?: "audio/mpeg"
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, name)
            put(MediaStore.Audio.Media.MIME_TYPE, mime)
            put(
                MediaStore.Audio.Media.RELATIVE_PATH,
                Environment.DIRECTORY_NOTIFICATIONS + "/Chronos",
            )
            put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
            // Hidden from other apps until the copy is complete.
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val collection =
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = contentResolver.insert(collection, values)
            ?: throw IOException("The phone refused to store the sound")
        try {
            val out = contentResolver.openOutputStream(uri)
                ?: throw IOException("The phone refused to store the sound")
            out.use { stream -> source.inputStream().use { it.copyTo(stream) } }
            values.clear()
            values.put(MediaStore.Audio.Media.IS_PENDING, 0)
            contentResolver.update(uri, values, null, null)
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
        return uri
    }

    companion object {
        private const val CHANNEL = "chronos/sounds"
        private const val PICK_SOUND = 4711
    }
}
