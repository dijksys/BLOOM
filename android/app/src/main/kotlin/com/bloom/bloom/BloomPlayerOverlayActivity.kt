package com.bloom.bloom

import android.app.Activity
import android.graphics.Color
import android.graphics.Rect
import android.graphics.drawable.ColorDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.view.animation.AccelerateInterpolator
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.SeekBar
import android.widget.TextView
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
    private lateinit var previousButton: ImageView
    private lateinit var playPauseButton: ImageView
    private lateinit var nextButton: ImageView

    private val handler = Handler(Looper.getMainLooper())
    private var client: BloomMediaSessionClient? = null
    private var controller: MediaControllerCompat? = null
    private var playbackState: PlaybackStateCompat? = null
    private var metadata: MediaMetadataCompat? = null
    private var durationMs = 0L
    private var artworkSizePx = 0
    private var seeking = false
    private var started = false
    private var closing = false
    private var lastTechnical = ""
    private var sourceBounds: Rect? = null
    private var startScaleX = 0.94f
    private var startScaleY = 0.94f
    private var startTranslationX = 0f
    private var startTranslationY = 0f

    private val progressTicker = object : Runnable {
        override fun run() {
            if (!started) return
            updateProgress()
            refreshTechnical()
            handler.postDelayed(this, 750L)
        }
    }

    private val reconnectRunnable = Runnable {
        if (started && controller == null && !closing) {
            disconnectSession()
            connectSession()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureWindow()
        setContentView(R.layout.activity_bloom_player_overlay)
        bindViews()
        setupControls()
        sourceBounds = intent?.sourceBounds?.let { Rect(it) }
        showEmptyState()
        applyDimensions()
        scrim.alpha = 0f
        card.alpha = 0f
        card.translationX = startTranslationX
        card.translationY = startTranslationY
        card.scaleX = startScaleX
        card.scaleY = startScaleY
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
                    if (controller == null || metadata == null) return
                    val target = seekBar.progress.toLong().coerceIn(0L, max(durationMs, 0L))
                    controller?.transportControls?.seekTo(target)
                }
            },
        )
        card.post {
            if (isFinishing) return@post
            scrim.animate()
                .alpha(1f)
                .setDuration(OPEN_DURATION_MS)
                .start()
            card.animate()
                .alpha(1f)
                .translationX(0f)
                .translationY(0f)
                .scaleX(1f)
                .scaleY(1f)
                .setDuration(OPEN_DURATION_MS)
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
        previousButton = findViewById(R.id.bloom_overlay_previous)
        playPauseButton = findViewById(R.id.bloom_overlay_play_pause)
        nextButton = findViewById(R.id.bloom_overlay_next)
    }

    private fun setupControls() {
        previousButton.setOnClickListener {
            if (controller != null && metadata != null) {
                controller?.transportControls?.skipToPrevious()
            }
        }
        playPauseButton.setOnClickListener {
            if (controller != null && metadata != null) {
                if (isActivePlayback(playbackState)) {
                    controller?.transportControls?.pause()
                } else {
                    controller?.transportControls?.play()
                }
            }
        }
        nextButton.setOnClickListener {
            if (controller != null && metadata != null) {
                controller?.transportControls?.skipToNext()
            }
        }
    }

    private fun isActivePlayback(state: PlaybackStateCompat?): Boolean =
        when (state?.state) {
            PlaybackStateCompat.STATE_PLAYING,
            PlaybackStateCompat.STATE_BUFFERING,
            PlaybackStateCompat.STATE_CONNECTING,
            -> true
            else -> false
        }

    private fun updateTransportControls() {
        val enabled = controller != null && metadata != null && !closing
        val active = isActivePlayback(playbackState)
        playPauseButton.setImageResource(
            if (active) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
        )
        val playDescription = getString(
            if (active) R.string.bloom_overlay_pause else R.string.bloom_overlay_play,
        )
        playPauseButton.contentDescription = playDescription
        for (button in listOf(previousButton, playPauseButton, nextButton)) {
            button.isEnabled = enabled
            button.alpha = if (enabled) 1f else 0.35f
        }
    }

    private fun applyDimensions() {
        positionCardFromWidgetSource()
    }

    private fun dp(value: Float): Int = BloomWidgetBitmapLoader.dpToPx(this, value)

    private fun systemInsets(): Pair<Int, Int> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val insets = windowManager.currentWindowMetrics.windowInsets
                .getInsetsIgnoringVisibility(
                    WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
                )
            return insets.top to insets.bottom
        }
        val insets = window.decorView.rootWindowInsets
        return (insets?.systemWindowInsetTop ?: 0) to (insets?.systemWindowInsetBottom ?: 0)
    }

    private fun setArtworkSize(sizePx: Int) {
        artworkSizePx = sizePx
        val params = artwork.layoutParams
        params.width = sizePx
        params.height = sizePx
        artwork.layoutParams = params
    }

    /**
     * Calcula tamaño y posición de la tarjeta a partir del rectángulo real del
     * widget (Intent.sourceBounds), con desplazamiento inferior discreto y
     * cobertura completa del widget cuando el espacio seguro lo permite.
     */
    private fun positionCardFromWidgetSource() {
        val metrics = resources.displayMetrics
        val screenWidth = metrics.widthPixels
        val screenHeight = metrics.heightPixels
        val rootLocation = IntArray(2)
        findViewById<View>(R.id.bloom_overlay_root).getLocationOnScreen(rootLocation)
        val source = sourceBounds?.let {
            Rect(
                it.left - rootLocation[0],
                it.top - rootLocation[1],
                it.right - rootLocation[0],
                it.bottom - rootLocation[1],
            )
        }
        val margin = dp(16f)
        val baseWidth = dp(280f)
        val maxWidth = max(1, screenWidth - margin * 2)
        val sourceWidth = source?.width() ?: 0
        val desiredWidth = max(baseWidth, sourceWidth)
        val cardWidth = desiredWidth.coerceAtMost(maxWidth)
            .coerceAtLeast(min(baseWidth, maxWidth))

        val (insetTop, insetBottom) = systemInsets()
        val safeTop = insetTop + dp(12f)
        val safeBottom = screenHeight - insetBottom - dp(12f)
        val maxCardHeight = max(1, safeBottom - safeTop)

        val maxCover = min(dp(164f), max(dp(132f), cardWidth - dp(40f)))
        val minCover = min(dp(132f), maxCover)
        var cover = maxCover
        var cardHeight = measureCardHeight(cardWidth, cover)
        while (cardHeight > maxCardHeight && cover > minCover) {
            cover = max(minCover, cover - dp(8f))
            cardHeight = measureCardHeight(cardWidth, cover)
        }
        cardHeight = max(1, cardHeight)

        val desiredCenterX = source?.centerX() ?: (screenWidth / 2)
        val minLeft = margin
        val maxLeft = max(minLeft, screenWidth - margin - cardWidth)
        val cardLeft = (desiredCenterX - cardWidth / 2).coerceIn(minLeft, maxLeft)

        val shift = dp(20f)
        val minTop = safeTop
        val maxTop = max(minTop, safeBottom - cardHeight)
        val cardTop = if (source != null) {
            val desiredCenterY = source.centerY() + shift
            val desiredTop = desiredCenterY - cardHeight / 2
            val containMin = max(minTop, source.bottom - cardHeight)
            val containMax = min(maxTop, source.top)
            if (containMin <= containMax) {
                desiredTop.coerceIn(containMin, containMax)
            } else {
                desiredTop.coerceIn(minTop, maxTop)
            }
        } else {
            val desiredCenterY = screenHeight / 2 + shift
            (desiredCenterY - cardHeight / 2).coerceIn(minTop, maxTop)
        }

        val params = card.layoutParams as FrameLayout.LayoutParams
        params.width = cardWidth
        params.height = cardHeight
        params.gravity = Gravity.TOP or Gravity.START
        params.leftMargin = cardLeft
        params.topMargin = cardTop
        card.layoutParams = params
        card.pivotX = cardWidth / 2f
        card.pivotY = cardHeight / 2f

        if (source != null && source.width() > 0 && source.height() > 0) {
            startScaleX = source.width().toFloat() / cardWidth.toFloat()
            startScaleY = source.height().toFloat() / cardHeight.toFloat()
            val finalCenterX = cardLeft + cardWidth / 2f
            val finalCenterY = cardTop + cardHeight / 2f
            startTranslationX = source.exactCenterX() - finalCenterX
            startTranslationY = source.exactCenterY() - finalCenterY
        } else {
            startScaleX = 0.94f
            startScaleY = 0.94f
            startTranslationX = 0f
            startTranslationY = 0f
        }
    }

    private fun measureCardHeight(cardWidth: Int, coverSize: Int): Int {
        setArtworkSize(coverSize)
        val params = card.layoutParams as FrameLayout.LayoutParams
        params.width = cardWidth
        params.height = FrameLayout.LayoutParams.WRAP_CONTENT
        params.gravity = Gravity.TOP or Gravity.START
        card.layoutParams = params
        val widthSpec = View.MeasureSpec.makeMeasureSpec(cardWidth, View.MeasureSpec.EXACTLY)
        val heightSpec = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        card.measure(widthSpec, heightSpec)
        return card.measuredHeight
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
        handler.removeCallbacks(reconnectRunnable)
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
        handler.removeCallbacks(reconnectRunnable)
    }

    override fun onConnected(controller: MediaControllerCompat) {
        handler.removeCallbacks(reconnectRunnable)
        this.controller = controller
        playbackState = controller.playbackState
        val currentMetadata = controller.metadata
        if (currentMetadata != null) {
            onMetadataChanged(currentMetadata)
        } else {
            showEmptyState()
        }
        updateProgress()
        updateTransportControls()
    }

    override fun onPlaybackStateChanged(state: PlaybackStateCompat?) {
        playbackState = state
        updateProgress()
        updateTransportControls()
    }

    override fun onMetadataChanged(metadata: MediaMetadataCompat?) {
        this.metadata = metadata
        val title = metadata?.getString(MediaMetadataCompat.METADATA_KEY_TITLE).orEmpty()
        if (metadata == null || title.isBlank()) {
            showEmptyState()
            return
        }
        val rawArtist = metadata.getString(MediaMetadataCompat.METADATA_KEY_ARTIST).orEmpty()
        val artist = rawArtist.ifBlank { getString(R.string.bloom_widget_unknown_artist) }
        titleView.text = title
        artistView.text = artist
        durationMs = metadata.getLong(MediaMetadataCompat.METADATA_KEY_DURATION)
            .takeIf { it > 0L } ?: 0L
        seekBar.max = max(durationMs, 1L).toInt()
        seekBar.isEnabled = durationMs > 0L
        updateArtwork(metadata)
        refreshTechnical(force = true)
        updateProgress()
        updateTransportControls()
    }

    override fun onConnectionFailed() {
        controller = null
        playbackState = null
        updateTransportControls()
        if (metadata == null) showEmptyState()
        if (started && !closing) {
            handler.removeCallbacks(reconnectRunnable)
            handler.postDelayed(reconnectRunnable, 1500L)
        }
    }

    private fun updateArtwork(metadata: MediaMetadataCompat) {
        val bitmap = metadata.getBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART)
            ?: metadata.getBitmap(MediaMetadataCompat.METADATA_KEY_DISPLAY_ICON)
        val targetPx = if (artworkSizePx > 0) artworkSizePx else dp(164f)
        if (bitmap != null) {
            artwork.setImageBitmap(BloomWidgetBitmapLoader.scaleToTarget(bitmap, targetPx))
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
        updateTransportControls()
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
        handler.removeCallbacks(reconnectRunnable)
        updateTransportControls()
        scrim.animate()
            .alpha(0f)
            .setDuration(CLOSE_DURATION_MS)
            .setInterpolator(AccelerateInterpolator())
            .start()
        card.animate()
            .alpha(0f)
            .translationX(startTranslationX)
            .translationY(startTranslationY)
            .scaleX(startScaleX)
            .scaleY(startScaleY)
            .setDuration(CLOSE_DURATION_MS)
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

    companion object {
        private const val OPEN_DURATION_MS = 280L
        private const val CLOSE_DURATION_MS = 240L
    }
}
