package com.bloom.bloom

import android.app.Activity
import android.content.ContentUris
import android.net.Uri
import android.os.Build
import android.provider.MediaStore

/** Descubre la música del dispositivo mediante MediaStore.Audio. */
object MediaStoreScanner {
    fun scan(activity: Activity): List<Map<String, Any?>> {
        val collection: Uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ARTIST,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.DATE_MODIFIED,
            MediaStore.Audio.Media.ALBUM_ID,
        )
        val selection = StringBuilder("${MediaStore.Audio.Media.IS_MUSIC} != 0")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            selection.append(" AND ${MediaStore.Audio.Media.IS_PENDING} = 0")
        }

        val rows = ArrayList<Map<String, Any?>>()
        activity.contentResolver.query(
            collection,
            projection,
            selection.toString(),
            null,
            "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC",
        )?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumArtistCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ARTIST)
            val durationCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val mimeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.MIME_TYPE)
            val nameCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
            val sizeCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.SIZE)
            val modifiedCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DATE_MODIFIED)
            val albumIdCol = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)

            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val mime = cursor.getString(mimeCol)
                val size = cursor.getLong(sizeCol)
                // Solo audio real: nada de vídeos, imágenes ni entradas vacías.
                if (mime == null || !mime.startsWith("audio/") || size <= 0) continue

                val duration = if (cursor.isNull(durationCol)) null else cursor.getLong(durationCol)
                val albumId = if (cursor.isNull(albumIdCol)) null else cursor.getLong(albumIdCol)
                val contentUri = ContentUris.withAppendedId(collection, id)
                val albumArtUri = albumId?.let {
                    ContentUris.withAppendedId(
                        MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI,
                        it,
                    ).toString()
                }

                rows.add(
                    mapOf(
                        "sourceId" to id.toString(),
                        "contentUri" to contentUri.toString(),
                        "title" to cursor.getString(titleCol),
                        "artist" to cursor.getString(artistCol),
                        "album" to cursor.getString(albumCol),
                        "albumArtist" to cursor.getString(albumArtistCol),
                        "fileName" to cursor.getString(nameCol),
                        "durationMs" to duration,
                        "mimeType" to mime,
                        "fileSize" to size,
                        "modifiedAt" to cursor.getLong(modifiedCol) * 1000L,
                        "albumArtUri" to albumArtUri,
                    ),
                )
            }
        }
        return rows
    }
}
