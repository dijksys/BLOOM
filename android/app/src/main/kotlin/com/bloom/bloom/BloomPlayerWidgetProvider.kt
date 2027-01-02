package com.bloom.bloom

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

/** Home Widget nativo 2×1 de BLOOM: superficie informativa que abre el overlay. */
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

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context.applicationContext)
            val ids = manager.getAppWidgetIds(
                ComponentName(context.applicationContext, BloomPlayerWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return
            val views = buildViews(context.applicationContext)
            for (id in ids) manager.updateAppWidget(id, views)
        }

        internal fun buildViews(context: Context): RemoteViews {
            val prefs = HomeWidgetPlugin.getData(context)
            val hasTrackFlag = (prefs.all["bloom_has_track"] as? Boolean) == true
            val rawTitle = (prefs.all["bloom_track_title"] as? String).orEmpty()
            val title = if (hasTrackFlag && rawTitle.isBlank()) {
                context.getString(R.string.bloom_widget_untitled)
            } else {
                rawTitle
            }
            val hasTrack = hasTrackFlag && title.isNotBlank()
            val rawArtist = (prefs.all["bloom_track_artist"] as? String).orEmpty()
            val artist = if (hasTrack && rawArtist.isBlank()) {
                context.getString(R.string.bloom_widget_unknown_artist)
            } else {
                rawArtist
            }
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
            // RemoteViews inyecta Intent.sourceBounds como fill-in Intent; Android
            // descarta ese fill-in con FLAG_IMMUTABLE, así que en API 31+ se usa
            // FLAG_MUTABLE con un Intent explícito a la Activity no exportada.
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val openPending = PendingIntent.getActivity(context, REQUEST_OPEN, openIntent, flags)
            views.setOnClickPendingIntent(R.id.bloom_widget_root, openPending)
            views.setContentDescription(
                R.id.bloom_widget_root,
                context.getString(R.string.bloom_widget_open),
            )

            if (!hasTrack) {
                views.setImageViewResource(
                    R.id.bloom_widget_artwork,
                    R.drawable.bloom_widget_cover_placeholder,
                )
                views.setTextViewText(
                    R.id.bloom_widget_title,
                    context.getString(R.string.bloom_widget_empty_title),
                )
                views.setTextViewText(
                    R.id.bloom_widget_artist,
                    context.getString(R.string.bloom_widget_empty_subtitle),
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
                views.setImageViewResource(
                    R.id.bloom_widget_artwork,
                    R.drawable.bloom_widget_cover_placeholder,
                )
            }
            return views
        }
    }
}
