package com.bloom.bloom

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat

/** Ejecuta Play/Pausa y Siguiente contra la MediaSession real de audio_service. */
class BloomPlayerWidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action != ACTION_PLAY_PAUSE && action != ACTION_NEXT) return
        val pendingResult = goAsync()
        val appContext = context.applicationContext
        val handler = Handler(Looper.getMainLooper())
        val client = BloomMediaSessionClient(appContext)
        var controller: MediaControllerCompat? = null
        var finished = false

        fun finish() {
            if (finished) return
            finished = true
            handler.removeCallbacksAndMessages(null)
            client.disconnect()
            try {
                pendingResult.finish()
            } catch (_: Throwable) {
            }
        }

        val timeout = Runnable { finish() }
        handler.postDelayed(timeout, 2500)

        val listener = object : BloomMediaSessionClient.Listener {
            override fun onConnected(mediaController: MediaControllerCompat) {
                if (finished) return
                controller = mediaController
                try {
                    when (action) {
                        ACTION_PLAY_PAUSE -> {
                            val state = mediaController.playbackState?.state
                            if (state == PlaybackStateCompat.STATE_PLAYING) {
                                mediaController.transportControls.pause()
                            } else {
                                mediaController.transportControls.play()
                            }
                        }
                        ACTION_NEXT -> mediaController.transportControls.skipToNext()
                    }
                } catch (_: Exception) {
                    finish()
                    return
                }
                BloomPlayerWidgetProvider.syncFromSession(appContext, mediaController)
                handler.postDelayed(
                    {
                        if (!finished) {
                            controller?.let {
                                BloomPlayerWidgetProvider.syncFromSession(appContext, it)
                            }
                            finish()
                        }
                    },
                    700,
                )
            }

            override fun onPlaybackStateChanged(state: PlaybackStateCompat?) {
                controller?.let {
                    if (!finished) BloomPlayerWidgetProvider.syncFromSession(appContext, it)
                }
            }

            override fun onMetadataChanged(metadata: MediaMetadataCompat?) {
                controller?.let {
                    if (!finished) BloomPlayerWidgetProvider.syncFromSession(appContext, it)
                }
            }

            override fun onConnectionFailed() {
                finish()
            }
        }
        client.connect(listener)
    }

    companion object {
        const val ACTION_PLAY_PAUSE = "com.bloom.bloom.widget.ACTION_PLAY_PAUSE"
        const val ACTION_NEXT = "com.bloom.bloom.widget.ACTION_NEXT"
    }
}
