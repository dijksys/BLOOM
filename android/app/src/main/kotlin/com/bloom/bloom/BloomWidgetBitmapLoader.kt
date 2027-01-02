package com.bloom.bloom

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import android.util.TypedValue
import java.io.File
import kotlin.math.max
import kotlin.math.roundToInt

/** Carga y reduce portadas para el widget y el reproductor flotante. */
object BloomWidgetBitmapLoader {
    private val cache = LruCache<String, Bitmap>(16)

    fun dpToPx(context: Context, dp: Float): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            dp,
            context.resources.displayMetrics,
        ).roundToInt()

    fun load(context: Context, path: String?, targetPx: Int): Bitmap? {
        if (path.isNullOrBlank()) return null
        val file = File(path)
        if (!file.exists() || !file.canRead() || file.length() <= 0L) return null
        val key = "${file.absolutePath}:${file.lastModified()}:$targetPx"
        cache.get(key)?.let { return it }
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var sample = 1
            while (
                bounds.outWidth / sample > targetPx * 2 ||
                bounds.outHeight / sample > targetPx * 2
            ) {
                sample *= 2
            }
            val decoded = BitmapFactory.decodeFile(
                file.absolutePath,
                BitmapFactory.Options().apply {
                    inSampleSize = sample
                    inPreferredConfig = Bitmap.Config.ARGB_8888
                },
            ) ?: return null
            val scaled = scaleToTarget(decoded, targetPx)
            if (scaled !== decoded) decoded.recycle()
            cache.put(key, scaled)
            scaled
        } catch (_: Exception) {
            null
        }
    }

    fun scaleToTarget(bitmap: Bitmap, targetPx: Int): Bitmap {
        val maxSide = max(bitmap.width, bitmap.height)
        if (maxSide <= targetPx || maxSide <= 0) return bitmap
        val scale = targetPx.toFloat() / maxSide
        val width = max(1, (bitmap.width * scale).roundToInt())
        val height = max(1, (bitmap.height * scale).roundToInt())
        return Bitmap.createScaledBitmap(bitmap, width, height, true)
    }
}
