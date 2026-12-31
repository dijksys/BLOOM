package com.bloom.bloom

import android.app.Activity
import android.media.MediaMetadataRetriever
import android.net.Uri
import java.io.File

/**
 * Extrae la portada embebida de una pista y la guarda en la caché de la app.
 * Devuelve `null` (y recuerda el resultado negativo) si no hay portada.
 */
object AlbumArtCache {
    fun load(activity: Activity, uriString: String, key: String): String? {
        if (uriString.isBlank()) return null
        val safeKey = key.replace(Regex("[^A-Za-z0-9_-]"), "_")
        val directory = File(activity.filesDir, "artwork").apply { mkdirs() }
        val file = File(directory, "$safeKey.jpg")
        val noneMarker = File(directory, "$safeKey.none")
        if (file.exists() && file.length() > 0) return file.absolutePath
        if (noneMarker.exists()) return null

        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(activity, Uri.parse(uriString))
            val picture = retriever.embeddedPicture
            if (picture != null && picture.isNotEmpty()) {
                val temp = File(directory, "$safeKey.tmp")
                temp.writeBytes(picture)
                if (temp.renameTo(file)) return file.absolutePath
                temp.delete()
            }
        } catch (_: Exception) {
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {
            }
        }
        try {
            noneMarker.writeText("")
        } catch (_: Exception) {
        }
        return null
    }
}
