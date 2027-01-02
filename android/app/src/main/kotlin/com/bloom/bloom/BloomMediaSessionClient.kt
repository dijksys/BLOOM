package com.bloom.bloom

import android.content.ComponentName
import android.content.Context
import android.os.Bundle
import android.support.v4.media.MediaBrowserCompat
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat

/**
 * Cliente MediaBrowserCompat/MediaControllerCompat para la única sesión de
 * audio_service de BLOOM. Nunca crea una MediaSession nueva.
 */
class BloomMediaSessionClient(context: Context) {
    interface Listener {
        fun onConnected(controller: MediaControllerCompat)
        fun onPlaybackStateChanged(state: PlaybackStateCompat?)
        fun onMetadataChanged(metadata: MediaMetadataCompat?)
        fun onConnectionFailed()
    }

    private val appContext = context.applicationContext
    private var browser: MediaBrowserCompat? = null
    private var controller: MediaControllerCompat? = null
    private var callback: MediaControllerCompat.Callback? = null
    private var released = false

    fun connect(listener: Listener) {
        disconnect()
        released = false
        val component = ComponentName(appContext, AUDIO_SERVICE_CLASS)
        val connection = object : MediaBrowserCompat.ConnectionCallback() {
            override fun onConnected() {
                if (released) {
                    disconnect()
                    return
                }
                val token = try {
                    browser?.sessionToken
                } catch (_: Exception) {
                    null
                }
                if (token == null) {
                    listener.onConnectionFailed()
                    return
                }
                val mediaController = try {
                    MediaControllerCompat(appContext, token)
                } catch (_: Exception) {
                    listener.onConnectionFailed()
                    return
                }
                controller = mediaController
                val mediaCallback = object : MediaControllerCompat.Callback() {
                    override fun onPlaybackStateChanged(state: PlaybackStateCompat?) {
                        if (!released) listener.onPlaybackStateChanged(state)
                    }

                    override fun onMetadataChanged(metadata: MediaMetadataCompat?) {
                        if (!released) listener.onMetadataChanged(metadata)
                    }
                }
                callback = mediaCallback
                mediaController.registerCallback(mediaCallback)
                listener.onConnected(mediaController)
            }

            override fun onConnectionSuspended() {
                if (!released) listener.onConnectionFailed()
            }

            override fun onConnectionFailed() {
                if (!released) listener.onConnectionFailed()
            }
        }
        browser = MediaBrowserCompat(appContext, component, connection, null as Bundle?)
        browser?.connect()
    }

    fun disconnect() {
        released = true
        val currentController = controller
        val currentCallback = callback
        if (currentController != null && currentCallback != null) {
            try {
                currentController.unregisterCallback(currentCallback)
            } catch (_: Exception) {
            }
        }
        callback = null
        controller = null
        try {
            browser?.disconnect()
        } catch (_: Exception) {
        }
        browser = null
    }

    companion object {
        const val AUDIO_SERVICE_CLASS = "com.ryanheise.audioservice.AudioService"
    }
}
