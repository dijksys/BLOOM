package com.bloom.bloom

import android.app.Activity
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.View
import android.view.WindowManager
import android.view.animation.AccelerateInterpolator
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.SeekBar
import android.widget.TextView
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import es.antonborri.home_widget.HomeWidgetPlugin
import java.util.Locale
import kotlin.math.max
import kotlin.math.min

/** Reproductor flotante nativo sobre el launcher, sin engine Flutter extra. */
class BloomPlayerOverlayActivity : Activity(), BloomMediaSessionClient.Listener {
    private lateinit var scrim: View
    private lateinit var card: View
    private lateinit var artwork: ImageView
    private lateinit var titleView: TextView
    private lateinit var artistView: TextView
    private lateinit var seekBar: SeekBar
    private lateinit var elapsedView: TextView
    private lateinit var durationView: TextView
    private lateinit var technicalView: TextView

    private val handler = Handler(Looper.getMainLooper())
    private var client: BloomMediaSessionClient? = null
    private var controller: MediaControllerCompat? = null
    private var playbackState: PlaybackStateCompat? = null
    private var metadata: MediaMetadataCompat? = null
    private var durationMs = 0L
    private var seeking = false
    private var started = false
    private var closing = false
    private var lastTechnical = ""

    private val progressTicker = object : Runnable {
        override fun run() {
            if (!started) return
            updateProgress()
            refreshTechnical()
            handler.postDelayed(this, 750L)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureWindow()
        setContentView(R.layout.activity_bloom_player_overlay)
        bindViews()
        applyDimensions()
        showEmptyState()
        scrim.alpha = 0f
        card.alpha = 0f
        card.scaleX = 0.94f
        card.scaleY = 0.94f
        scrim.setOnClickListener { dismissOverlay() }
        card.setOnClickListener { }
        findViewById<ImageView>(R.id.bloom_overlay_close).setOnClickListener {
            dismissOverlay()
        }
        seekBar.setOnSeekBarChangeListener(
            object : SeekBar.OnSeekBarChangeListener {
                override fun onProgressChanged(seekBar: SeekBar, progress: Int, fromUser: Boolean) {
                    if (fromUser) {
                        seeking = true
                        elapsedView.text = formatDuration(progress.toLong())
                    }
                }

                override fun onStartTrackingTouch(seekBar: SeekBar) {
                    seeking = true
                }

                override fun onStopTrackingTouch(seekBar: SeekBar) {
                    seeking = false
                    val target = seekBar.progress.toLong().coerceIn(0L, max(durationMs, 0L))
                    controller?.transportControls?.seekTo(target)
                }
            },
        )
        card.post {
            if (isFinishing) return@post
            scrim.animate()
                .alpha(1f)
                .setDuration(250L)
                .start()
            card.animate()
                .alpha(1f)
                .scaleX(1f)
                .scaleY(1f)
                .setDuration(250L)
                .setInterpolator(DecelerateInterpolator())
                .start()
        }
    }

    private fun configureWindow() {
        window.setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
        window.addFlags(WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }
    }

    private fun bindViews() {
        scrim = findViewById(R.id.bloom_overlay_scrim)
        card = findViewById(R.id.bloom_overlay_card)
        artwork = findViewById(R.id.bloom_overlay_artwork)
        titleView = findViewById(R.id.bloom_overlay_title)
        artistView = findViewById(R.id.bloom_overlay_artist)
        seekBar = findViewById(R.id.bloom_overlay_seek)
        elapsedView = findViewById(R.id.bloom_overlay_elapsed)
        durationView = findViewById(R.id.bloom_overlay_duration)
        technicalView = findViewById(R.id.bloom_overlay_technical)
    }

    private fun applyDimensions() {
        val metrics = resources.displayMetrics
        val margin = BloomWidgetBitmapLoader.dpToPx(this, 20f)
        val width = min(
            BloomWidgetBitmapLoader.dpToPx(this, 280f),
            max(BloomWidgetBitmapLoader.dpToPx(this, 220f), metrics.widthPixels - margin * 2),
        )
        val layoutParams = card.layoutParams as FrameLayout.LayoutParams
        layoutParams.width = width
        card.layoutParams = layoutParams
        val cover = min(
            BloomWidgetBitmapLoader.dpToPx(this, 184f),
            max(BloomWidgetBitmapLoader.dpToPx(this, 120f), width - BloomWidgetBitmapLoader.dpToPx(this, 40f)),
        )
        val coverParams = artwork.layoutParams
        coverParams.width = cover
        coverParams.height = cover
        artwork.layoutParams = coverParams
    }

    override fun onStart() {
        super.onStart()
        started = true
        connectSession()
        handler.removeCallbacks(progressTicker)
        handler.post(progressTicker)
    }

    override fun onStop() {
        started = false
        handler.removeCallbacks(progressTicker)
        disconnectSession()
        super.onStop()
    }

    override fun onDestroy() {
        started = false
        handler.removeCallbacksAndMessages(null)
        disconnectSession()
        super.onDestroy()
    }

    private fun connectSession() {
        if (client != null) return
        val newClient = BloomMediaSessionClient(this)
        client = newClient
        newClient.connect(this)
    }

    private fun disconnectSession() {
        client?.disconnect()
        client = null
        controller = null
    }

    override fun onConnected(controller: MediaControllerCompat) {
        this.controller = controller
        playbackState = controller.playbackState
        val currentMetadata = controller.metadata
        if (currentMetadata != null) {
            onMetadataChanged(currentMetadata)
        } else {
            showEmptyState()
        }
        updateProgress()
    }

    override fun onPlaybackStateChanged(state: PlaybackStateCompat?) {
        playbackState = state
        updateProgress()
    }

    override fun onMetadataChanged(metadata: MediaMetadataCompat?) {
        this.metadata = metadata
        val title = metadata?.getString(MediaMetadataCompat.METADATA_KEY_TITLE).orEmpty()
        if (metadata == null || title.isBlank()) {
            showEmptyState()
            return
        }
        val artist = metadata.getString(MediaMetadataCompat.METADATA_KEY_ARTIST).orEmpty()
        titleView.text = title
        artistView.text = artist
        durationMs = metadata.getLong(MediaMetadataCompat.METADATA_KEY_DURATION)
            .takeIf { it > 0L } ?: 0L
        seekBar.max = max(durationMs, 1L).toInt()
        seekBar.isEnabled = durationMs > 0L
        updateArtwork(metadata)
        refreshTechnical(force = true)
        updateProgress()
    }

    override fun onConnectionFailed() {
        showEmptyState()
    }

    private fun updateArtwork(metadata: MediaMetadataCompat) {
        val bitmap = metadata.getBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART)
            ?: metadata.getBitmap(MediaMetadataCompat.METADATA_KEY_DISPLAY_ICON)
        val targetPx = BloomWidgetBitmapLoader.dpToPx(this, 184f)
        if (bitmap != null) {
            val scaled = BloomWidgetBitmapLoader.scaleToTarget(bitmap, targetPx)
            artwork.setImageBitmap(scaled)
            return
        }
        val path = HomeWidgetPlugin.getData(this)
            .getString("bloom_artwork_path", "")
            ?.takeIf { it.isNotBlank() }
        val local = BloomWidgetBitmapLoader.load(this, path, targetPx)
        if (local != null) {
            artwork.setImageBitmap(local)
        } else {
            artwork.setImageResource(R.drawable.bloom_widget_cover_placeholder)
        }
    }

    private fun showEmptyState() {
        metadata = null
        durationMs = 0L
        titleView.text = getString(R.string.bloom_widget_empty_title)
        artistView.text = getString(R.string.bloom_widget_empty_subtitle)
        artwork.setImageResource(R.drawable.bloom_widget_cover_placeholder)
        seekBar.max = 1
        seekBar.progress = 0
        seekBar.isEnabled = false
        elapsedView.text = formatDuration(0L)
        durationView.text = formatDuration(0L)
        technicalView.text = ""
        lastTechnical = ""
    }

    private fun refreshTechnical(force: Boolean = false) {
        val text = HomeWidgetPlugin.getData(this)
            .getString("bloom_technical_info", "")
            .orEmpty()
        if (force || text != lastTechnical) {
            lastTechnical = text
            technicalView.text = text
        }
    }

    private fun updateProgress() {
        if (seeking) return
        if (durationMs <= 0L) {
            elapsedView.text = formatDuration(0L)
            durationView.text = formatDuration(0L)
            return
        }
        val state = playbackState
        var position = state?.position ?: 0L
        if (state?.state == PlaybackStateCompat.STATE_PLAYING) {
            val delta = SystemClock.elapsedRealtime() - state.lastPositionUpdateTime
            if (delta > 0L) {
                val speed = state.playbackSpeed.takeIf { it > 0f } ?: 1f
                position += (delta * speed).toLong()
            }
        }
        position = position.coerceIn(0L, durationMs)
        seekBar.progress = position.toInt()
        elapsedView.text = formatDuration(position)
        durationView.text = formatDuration(durationMs)
    }

    private fun formatDuration(ms: Long): String {
        val totalSeconds = max(0L, ms / 1000L)
        val hours = totalSeconds / 3600L
        val minutes = (totalSeconds % 3600L) / 60L
        val seconds = totalSeconds % 60L
        return if (hours > 0L) {
            String.format(Locale.US, "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            String.format(Locale.US, "%d:%02d", minutes, seconds)
        }
    }

    private fun dismissOverlay() {
        if (closing) return
        closing = true
        started = false
        handler.removeCallbacks(progressTicker)
        scrim.animate()
            .alpha(0f)
            .setDuration(200L)
            .setInterpolator(AccelerateInterpolator())
            .start()
        card.animate()
            .alpha(0f)
            .scaleX(0.94f)
            .scaleY(0.94f)
            .setDuration(200L)
            .setInterpolator(AccelerateInterpolator())
            .withEndAction {
                if (!isFinishing) {
                    finish()
                    @Suppress("DEPRECATION")
                    overridePendingTransition(0, 0)
                }
            }
            .start()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        dismissOverlay()
    }
}
