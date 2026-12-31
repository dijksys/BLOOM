package com.bloom.bloom

import android.app.Activity
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri

/**
 * Lee únicamente información técnica verificable del archivo:
 * MediaExtractor (códec, frecuencia, canales, bitrate), MediaMetadataRetriever
 * (bitrate de respaldo) y cabeceras FLAC/WAV (profundidad de bits real).
 * Si un valor no puede verificarse, no se incluye en el resultado.
 */
object TechnicalMetadataReader {
    fun read(activity: Activity, uriString: String): Map<String, Any?> {
        val result = HashMap<String, Any?>()
        if (uriString.isBlank()) return result
        val uri = Uri.parse(uriString)
        val resolver = activity.contentResolver

        // 1. Pistas de audio vía MediaExtractor.
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(activity, uri, null)
            for (i in 0 until extractor.trackCount) {
                val format = extractor.getTrackFormat(i)
                val mime = format.getString(MediaFormat.KEY_MIME) ?: continue
                if (!mime.startsWith("audio/")) continue
                result["codec"] = mime
                if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                    result["sampleRateHz"] = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                }
                if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                    result["channels"] = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                }
                if (format.containsKey(MediaFormat.KEY_BIT_RATE)) {
                    val bitrate = format.getInteger(MediaFormat.KEY_BIT_RATE)
                    if (bitrate > 0) result["bitrateBps"] = bitrate
                }
                break
            }
        } catch (_: Exception) {
            // El archivo puede no ser indexable por MediaExtractor; se intenta el resto.
        } finally {
            try {
                extractor.release()
            } catch (_: Exception) {
            }
        }

        // 2. Respaldo de bitrate con MediaMetadataRetriever.
        if (!result.containsKey("bitrateBps")) {
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(activity, uri)
                val bitrate = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_BITRATE)
                    ?.toLongOrNull()
                if (bitrate != null && bitrate > 0) {
                    result["bitrateBps"] = bitrate.toInt()
                }
            } catch (_: Exception) {
            } finally {
                try {
                    retriever.release()
                } catch (_: Exception) {
                }
            }
        }

        // 3. Cabeceras contenedoras (FLAC / WAV) para datos exactos.
        val header = readHeader(resolver, uri, 64 * 1024)
        if (header != null) {
            if (header.size >= 26 && header[0] == 'f'.code.toByte() &&
                header[1] == 'L'.code.toByte() && header[2] == 'a'.code.toByte() &&
                header[3] == 'C'.code.toByte()
            ) {
                parseFlacStreamInfo(header, result)
            } else if (header.size >= 44 && header[0] == 'R'.code.toByte() &&
                header[1] == 'I'.code.toByte() && header[2] == 'F'.code.toByte() &&
                header[3] == 'F'.code.toByte()
            ) {
                parseWavFmt(header, result)
            }
        }
        return result
    }

    private fun readHeader(
        resolver: android.content.ContentResolver,
        uri: Uri,
        maxBytes: Int,
    ): ByteArray? {
        return try {
            resolver.openInputStream(uri)?.use { input ->
                val buffer = ByteArray(maxBytes)
                var total = 0
                while (total < maxBytes) {
                    val read = input.read(buffer, total, maxBytes - total)
                    if (read <= 0) break
                    total += read
                }
                buffer.copyOf(total)
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun parseFlacStreamInfo(header: ByteArray, result: MutableMap<String, Any?>) {
        // fLaC (4) + cabecera de bloque (4) + STREAMINFO (empieza en offset 8).
        val b18 = header[18].toInt() and 0xFF
        val b19 = header[19].toInt() and 0xFF
        val b20 = header[20].toInt() and 0xFF
        val b21 = header[21].toInt() and 0xFF
        val sampleRate = (b18 shl 12) or (b19 shl 4) or (b20 shr 4)
        val channels = ((b20 shr 1) and 0x07) + 1
        val bitsPerSample = (((b20 and 0x01) shl 4) or (b21 shr 4)) + 1
        if (sampleRate > 0) result["sampleRateHz"] = sampleRate
        result["channels"] = channels
        if (bitsPerSample > 0) result["bitDepth"] = bitsPerSample
        // MediaExtractor puede exponer FLAC como PCM genérico ("audio/raw");
        // la cabecera STREAMINFO confirma el códec real.
        result["codec"] = "audio/flac"
    }

    private fun parseWavFmt(header: ByteArray, result: MutableMap<String, Any?>) {
        // Recorre chunks RIFF hasta "fmt ".
        var offset = 12
        while (offset + 8 <= header.size) {
            val id = String(header, offset, 4, Charsets.US_ASCII)
            val size = le32(header, offset + 4)
            val data = offset + 8
            if (id == "fmt " && data + 16 <= header.size) {
                val audioFormat = le16(header, data)
                val channels = le16(header, data + 2)
                val sampleRate = le32(header, data + 4)
                val byteRate = le32(header, data + 8)
                val bitsPerSample = le16(header, data + 14)
                if (sampleRate > 0) result["sampleRateHz"] = sampleRate
                if (channels > 0) result["channels"] = channels
                if (bitsPerSample > 0) result["bitDepth"] = bitsPerSample
                if (byteRate > 0) result["bitrateBps"] = byteRate * 8
                if (!result.containsKey("codec")) {
                    result["codec"] = if (audioFormat == 3) "audio/float" else "audio/raw"
                }
                return
            }
            if (size < 0) return
            offset = data + size + (size and 1)
        }
    }

    private fun le16(bytes: ByteArray, offset: Int): Int =
        (bytes[offset].toInt() and 0xFF) or ((bytes[offset + 1].toInt() and 0xFF) shl 8)

    private fun le32(bytes: ByteArray, offset: Int): Int =
        (bytes[offset].toInt() and 0xFF) or
            ((bytes[offset + 1].toInt() and 0xFF) shl 8) or
            ((bytes[offset + 2].toInt() and 0xFF) shl 16) or
            ((bytes[offset + 3].toInt() and 0xFF) shl 24)
}
