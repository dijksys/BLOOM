package com.bloom.bloom

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import es.antonborri.home_widget.HomeWidgetPlugin

/** Home Widget nativo 2×1 de BLOOM (RemoteViews sobre la sesión existente). */
class BloomPlayerWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val views = buildViews(context)
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }

    companion object {
        const val ACTION_OPEN_OVERLAY = "com.bloom.bloom.widget.ACTION_OPEN_OVERLAY"
        private const val REQUEST_OPEN = 4100
        private const val REQUEST_PLAY_PAUSE = 4101
        private const val REQUEST_NEXT = 4102

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context.applicationContext)
            val ids = manager.getAppWidgetIds(
                ComponentName(context.applicationContext, BloomPlayerWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return
            val views = buildViews(context.applicationContext)
            for (id in ids) manager.updateAppWidget(id, views)
        }

        /** Sincroniza la instantánea mínima con el estado real de MediaSession. */
        fun syncFromSession(context: Context, controller: MediaControllerCompat) {
            val appContext = context.applicationContext
            val prefs = HomeWidgetPlugin.getData(appContext)
            val editor = prefs.edit()
            val state = controller.playbackState
            if (state != null) {
                editor.putBoolean(
                    "bloom_is_playing",
                    state.state == PlaybackStateCompat.STATE_PLAYING,
                )
            }
            val metadata = controller.metadata
            val title = metadata?.getString(MediaMetadataCompat.METADATA_KEY_TITLE)
            if (!title.isNullOrBlank()) {
                editor.putBoolean("bloom_has_track", true)
                editor.putString("bloom_track_title", title)
                editor.putString(
                    "bloom_track_artist",
                    metadata.getString(MediaMetadataCompat.METADATA_KEY_ARTIST) ?: "",
                )
                val id = metadata.getString(MediaMetadataCompat.METADATA_KEY_MEDIA_ID)
                    ?.toLongOrNull()
                if (id != null) editor.putLong("bloom_track_id", id)
                val duration = metadata.getLong(MediaMetadataCompat.METADATA_KEY_DURATION)
                if (duration > 0L) editor.putLong("bloom_duration_ms", duration)
                val artUri = metadata.getString(MediaMetadataCompat.METADATA_KEY_DISPLAY_ICON_URI)
                    ?: metadata.getString(MediaMetadataCompat.METADATA_KEY_ART_URI)
                if (!artUri.isNullOrBlank() && artUri.startsWith("file://")) {
                    val path = Uri.parse(artUri).path
                    if (!path.isNullOrBlank()) editor.putString("bloom_artwork_path", path)
                }
            }
            editor.apply()
            updateAll(appContext)
        }

        internal fun buildViews(context: Context): RemoteViews {
            val prefs = HomeWidgetPlugin.getData(context)
            val title = (prefs.all["bloom_track_title"] as? String).orEmpty()
            val artist = (prefs.all["bloom_track_artist"] as? String).orEmpty()
            val hasTrack = (prefs.all["bloom_has_track"] as? Boolean) == true &&
                title.isNotBlank()
            val isPlaying = (prefs.all["bloom_is_playing"] as? Boolean) == true
            val artworkPath = (prefs.all["bloom_artwork_path"] as? String).orEmpty()
            val views = RemoteViews(context.packageName, R.layout.bloom_player_widget)
            val openIntent = Intent(context, BloomPlayerOverlayActivity::class.java).apply {
                action = ACTION_OPEN_OVERLAY
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_EXCLUDE_FROM_RECENTS or
                        Intent.FLAG_ACTIVITY_NO_ANIMATION,
                )
            }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val openPending = PendingIntent.getActivity(context, REQUEST_OPEN, openIntent, flags)
            views.setOnClickPendingIntent(R.id.bloom_widget_root, openPending)

            if (!hasTrack) {
                views.setImageViewResource(R.id.bloom_widget_artwork, R.drawable.bloom_widget_cover_placeholder)
                views.setTextViewText(R.id.bloom_widget_title, context.getString(R.string.bloom_widget_empty_title))
                views.setTextViewText(R.id.bloom_widget_artist, context.getString(R.string.bloom_widget_empty_subtitle))
                views.setImageViewResource(R.id.bloom_widget_play_pause, R.drawable.ic_widget_play)
                views.setImageViewResource(R.id.bloom_widget_next, R.drawable.ic_widget_next)
                views.setInt(R.id.bloom_widget_play_pause, "setImageAlpha", 90)
                views.setInt(R.id.bloom_widget_next, "setImageAlpha", 90)
                views.setContentDescription(
                    R.id.bloom_widget_play_pause,
                    context.getString(R.string.bloom_widget_play),
                )
                views.setContentDescription(
                    R.id.bloom_widget_next,
                    context.getString(R.string.bloom_widget_next),
                )
                return views
            }

            views.setTextViewText(R.id.bloom_widget_title, title)
            views.setTextViewText(R.id.bloom_widget_artist, artist)
            val bitmap = BloomWidgetBitmapLoader.load(
                context,
                artworkPath,
                BloomWidgetBitmapLoader.dpToPx(context, 48f),
            )
            if (bitmap != null) {
                views.setImageViewBitmap(R.id.bloom_widget_artwork, bitmap)
            } else {
                views.setImageViewResource(R.id.bloom_widget_artwork, R.drawable.bloom_widget_cover_placeholder)
            }
            views.setImageViewResource(
                R.id.bloom_widget_play_pause,
                if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
            )
            views.setInt(R.id.bloom_widget_play_pause, "setImageAlpha", 255)
            views.setInt(R.id.bloom_widget_next, "setImageAlpha", 255)
            views.setContentDescription(
                R.id.bloom_widget_play_pause,
                context.getString(
                    if (isPlaying) R.string.bloom_widget_pause else R.string.bloom_widget_play,
                ),
            )
            views.setContentDescription(
                R.id.bloom_widget_next,
                context.getString(R.string.bloom_widget_next),
            )
            val playIntent = Intent(context, BloomPlayerWidgetActionReceiver::class.java).apply {
                action = BloomPlayerWidgetActionReceiver.ACTION_PLAY_PAUSE
            }
            val nextIntent = Intent(context, BloomPlayerWidgetActionReceiver::class.java).apply {
                action = BloomPlayerWidgetActionReceiver.ACTION_NEXT
            }
            views.setOnClickPendingIntent(
                R.id.bloom_widget_play_pause,
                PendingIntent.getBroadcast(context, REQUEST_PLAY_PAUSE, playIntent, flags),
            )
            views.setOnClickPendingIntent(
                R.id.bloom_widget_next,
                PendingIntent.getBroadcast(context, REQUEST_NEXT, nextIntent, flags),
            )
            return views
        }
    }
}
