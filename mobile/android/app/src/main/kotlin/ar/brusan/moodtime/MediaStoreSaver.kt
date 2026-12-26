package ar.brusan.moodtime

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.io.FileOutputStream

/**
 * Saves exported Moodtime atmospheric PNG posters into Pictures/Moodtime
 * using scoped MediaStore on API 29+ and legacy Pictures directory fallback on API 24-28.
 */
object MediaStoreSaver {

    private const val SUBFOLDER = "Moodtime"
    private const val MIME_PNG = "image/png"

    fun savePng(context: Context, bytes: ByteArray, rawFilename: String): Boolean {
        if (bytes.isEmpty()) return false
        val safeName = sanitizeFilename(rawFilename)

        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveScoped(context, bytes, safeName)
        } else {
            saveLegacy(context, bytes, safeName)
        }
    }

    private fun sanitizeFilename(raw: String): String {
        val base = raw
            .substringAfterLast('/')
            .substringAfterLast('\\')
            .replace(Regex("[^A-Za-z0-9._-]"), "_")
            .trim('_')
        val fallback = if (base.isEmpty()) "moodtime_poster_${System.currentTimeMillis()}" else base
        return if (fallback.lowercase().endsWith(".png")) fallback else "$fallback.png"
    }

    private fun saveScoped(context: Context, bytes: ByteArray, filename: String): Boolean {
        val resolver = context.contentResolver
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, filename)
            put(MediaStore.Images.Media.MIME_TYPE, MIME_PNG)
            put(
                MediaStore.Images.Media.RELATIVE_PATH,
                "${Environment.DIRECTORY_PICTURES}/$SUBFOLDER",
            )
            put(MediaStore.Images.Media.IS_PENDING, 1)
        }

        val uri = try {
            resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
        } catch (_: Exception) {
            null
        } ?: return false

        return try {
            val out = resolver.openOutputStream(uri)
                ?: throw IllegalStateException("Unable to open MediaStore output stream")
            out.use { it.write(bytes) }

            val finalizeValues = ContentValues().apply {
                put(MediaStore.Images.Media.IS_PENDING, 0)
            }
            resolver.update(uri, finalizeValues, null, null)
            true
        } catch (_: Exception) {
            try {
                resolver.delete(uri, null, null)
            } catch (_: Exception) {
                // Ignore cleanup errors.
            }
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun saveLegacy(context: Context, bytes: ByteArray, filename: String): Boolean {
        return try {
            val picturesDir =
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
            val targetDir = File(picturesDir, SUBFOLDER)
            if (!targetDir.exists() && !targetDir.mkdirs()) {
                return false
            }
            val file = File(targetDir, filename)
            FileOutputStream(file).use { it.write(bytes) }
            MediaScannerConnection.scanFile(
                context,
                arrayOf(file.absolutePath),
                arrayOf(MIME_PNG),
                null,
            )
            true
        } catch (_: SecurityException) {
            false
        } catch (_: Exception) {
            false
        }
    }
}
