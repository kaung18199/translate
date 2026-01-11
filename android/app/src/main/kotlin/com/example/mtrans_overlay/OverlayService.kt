package com.example.mtrans_overlay

import android.app.*
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Color
import android.graphics.PixelFormat
import android.os.Build
import android.os.IBinder
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.localbroadcastmanager.content.LocalBroadcastManager
import org.json.JSONArray
import java.io.File
import kotlin.math.abs

class OverlayService : Service() {
    
    private var windowManager: WindowManager? = null
    private var floatingButton: View? = null
    private var closeZone: View? = null
    private var overlayView: View? = null
    
    private var buttonParams: WindowManager.LayoutParams? = null
    private var closeZoneParams: WindowManager.LayoutParams? = null
    
    private var isOverlayShowing = false
    private var isDragging = false
    
    private var initialX = 0
    private var initialY = 0
    private var initialTouchX = 0f
    private var initialTouchY = 0f
    
    // Backend က ပြန်လာတဲ့ data သိမ်းဖို့
    private var recognizedTexts: List<RecognizedText> = emptyList()
    private var screenshotPath: String? = null

    private var screenshotWidth: Int = 0
    private var screenshotHeight: Int = 0
    
    companion object {
        private const val NOTIFICATION_ID = 1
        private const val CHANNEL_ID = "mtrans_overlay_channel"
        const val ACTION_SHOW_BUTTON = "ACTION_SHOW_BUTTON"
        const val ACTION_HIDE_BUTTON = "ACTION_HIDE_BUTTON"
        const val ACTION_UPDATE_OVERLAY = "ACTION_UPDATE_OVERLAY"
        const val EXTRA_RECOGNIZED_TEXTS = "EXTRA_RECOGNIZED_TEXTS"
        const val EXTRA_SCREENSHOT_PATH = "EXTRA_SCREENSHOT_PATH"
        const val ACTION_HIDE_SPINNER = "ACTION_HIDE_SPINNER"

        private const val CLOSE_ZONE_THRESHOLD = 150 // pixels
    }
    
    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, createNotification())
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_SHOW_BUTTON -> showFloatingButton()
            ACTION_HIDE_BUTTON -> hideFloatingButton()

            // ✅ NEW: Handle hide spinner command
            ACTION_HIDE_SPINNER -> {
                android.util.Log.d("OverlayService", "🛑 Received ACTION_HIDE_SPINNER")
                hideLoadingSpinner()
            }

            ACTION_UPDATE_OVERLAY -> {
                val textsJson = intent.getStringExtra(EXTRA_RECOGNIZED_TEXTS)
                screenshotPath = intent.getStringExtra(EXTRA_SCREENSHOT_PATH)
                currentScreenshotPath = screenshotPath
    
                // ✅ NEW: Get dimensions from backend response
                val processedWidth = intent.getIntExtra("PROCESSED_WIDTH", 0)
                val processedHeight = intent.getIntExtra("PROCESSED_HEIGHT", 0)
    
                if (processedWidth > 0 && processedHeight > 0) {
                    screenshotWidth = processedWidth
                    screenshotHeight = processedHeight
                    android.util.Log.d("OverlayService", "📐 Using backend dimensions: ${screenshotWidth}x${screenshotHeight}")
                } else {
                    // Fallback: Get from screenshot file
                    screenshotPath?.let { path ->
                        val options = BitmapFactory.Options().apply {
                            inJustDecodeBounds = true
                        }
                        BitmapFactory.decodeFile(path, options)
                        screenshotWidth = options.outWidth
                        screenshotHeight = options.outHeight
                    }
                }
    
                recognizedTexts = parseRecognizedTexts(textsJson ?: "[]")
                hideLoadingSpinner()
                showOverlay()
            }
        }
        return START_STICKY
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "MTrans Overlay Service",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Translation service running"
                setShowBadge(false)
            }
            
            val notificationManager = getSystemService(NotificationManager::class.java)
            notificationManager.createNotificationChannel(channel)
        }
    }
    
    private fun createNotification(): Notification {
        val intent = packageManager.getLaunchIntentForPackage(packageName)
        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            intent,
            PendingIntent.FLAG_IMMUTABLE
        )
        
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("MTrans")
            .setContentText("Translation service is running")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(pendingIntent)
            .setOngoing(true)
            .build()
    }
    
    private fun showFloatingButton() {
        if (floatingButton != null) return
        
        buttonParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = 300
            y = 300
        }
        
        floatingButton = createFloatingButtonView()
        windowManager?.addView(floatingButton, buttonParams)
    }
    
    private fun createFloatingButtonView(): View {
        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, 0, 0, 0)
        }
    
        val button = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = android.view.Gravity.CENTER
    
            val size = 140
            layoutParams = LinearLayout.LayoutParams(size, size)
    
            // Black background with shadow
            background = android.graphics.drawable.GradientDrawable().apply {
                shape = android.graphics.drawable.GradientDrawable.OVAL
                setColor(Color.BLACK) // Changed to BLACK
                setStroke(4, Color.WHITE)
                cornerRadii = floatArrayOf(size/2f, size/2f, size/2f, size/2f, size/2f, size/2f, size/2f, size/2f)
            }
    
            elevation = 12f
    
            // Icon container
            val iconContainer = FrameLayout(this@OverlayService).apply {
                layoutParams = LinearLayout.LayoutParams(80, 80)
            }
    
            // Camera icon (visible when not loading)
            val cameraIcon = ImageView(this@OverlayService).apply {
                setImageResource(android.R.drawable.ic_menu_sort_alphabetically)
                setColorFilter(Color.WHITE, android.graphics.PorterDuff.Mode.SRC_IN)
                scaleType = ImageView.ScaleType.FIT_CENTER
                layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT
                )
            }
    
            // Loading spinner (invisible by default)
            val loadingSpinner = ImageView(this@OverlayService).apply {
                setImageResource(android.R.drawable.ic_popup_sync) // Using system sync icon
                scaleType = ImageView.ScaleType.FIT_CENTER
                layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT
                )
                visibility = View.GONE
            }
    
            iconContainer.addView(cameraIcon)
            iconContainer.addView(loadingSpinner)
            addView(iconContainer)

            setOnTouchListener { view, event ->
                when (event.action) {
                    MotionEvent.ACTION_DOWN -> {
                        initialX = buttonParams?.x ?: 0
                        initialY = buttonParams?.y ?: 0
                        initialTouchX = event.rawX
                        initialTouchY = event.rawY
                        isDragging = false
                
                        // Press effect - scale down
                        animate()
                            .scaleX(0.92f)
                            .scaleY(0.92f)
                            .alpha(0.9f)
                            .setDuration(100)
                            .start()
                
                        // Show close zone immediately
                        showCloseZone()
                        true
                    }
        
                    MotionEvent.ACTION_MOVE -> {
                        val deltaX = event.rawX - initialTouchX
                        val deltaY = event.rawY - initialTouchY
            
                        if (abs(deltaX) > 15 || abs(deltaY) > 15) {
                            isDragging = true
                            // Reset to normal when dragging
                            animate()
                                .scaleX(1.0f)
                                .scaleY(1.0f)
                                .alpha(1.0f)
                                .setDuration(100)
                                .start()
                        }
            
                        buttonParams?.let { params ->
                            params.x = (initialX + deltaX).toInt()
                            params.y = (initialY + deltaY).toInt()
                            windowManager?.updateViewLayout(floatingButton, params)
                        }
            
                        // Update close zone highlight based on position
                        updateCloseZoneHighlight(event.rawY)
                        true
                    }
        
                    // Button click handler တွင်:
                    MotionEvent.ACTION_UP -> {
                        animate()
                            .scaleX(1.0f)
                            .scaleY(1.0f)
                            .alpha(1.0f)
                            .setDuration(150)
                            .start()
    
                        hideCloseZone()
    
                        if (!isDragging) {
                            android.util.Log.d("OverlayService", "👆 Button clicked - starting screenshot")
        
                            // ✅ IMMEDIATELY show loading (no delay!)
                            showLoadingSpinner()
        
                            // ✅ IMMEDIATELY trigger screenshot (no 300ms delay!)
                            triggerScreenshot()
        
                        } else {
                            android.util.Log.d("OverlayService", "🎯 Button dragged")
                            if (isInCloseZone(event.rawY)) {
                                android.util.Log.d("OverlayService", "❌ Closing services")
                                stopAllServices()
                            }
                        }
                        true
                    }

        
                    else -> false
                }
            }
        }
    
        container.addView(button)
        return container
    }

    private fun triggerScreenshot() {
        android.util.Log.d("OverlayService", "🎯 triggerScreenshot() called")
        
        // Use LOCAL broadcast manager (app-internal only)
        val intent = Intent("com.example.mtrans_overlay.TRIGGER_SCREENSHOT")
        val sent = LocalBroadcastManager.getInstance(this).sendBroadcast(intent)
        
        android.util.Log.d("OverlayService", "📡 LOCAL Screenshot trigger broadcast sent")
    }
    
    private fun stopAllServices() {
        android.util.Log.d("OverlayService", "🛑 stopAllServices() called")
        
        // Stop ScreenshotService
        val screenshotServiceIntent = Intent(this, ScreenshotService::class.java)
        stopService(screenshotServiceIntent)
        android.util.Log.d("OverlayService", "✅ ScreenshotService stop requested")
        
        // Send broadcast to notify Flutter that services stopped
        val stopIntent = Intent("com.example.mtrans_overlay.SERVICE_STOPPED")
        LocalBroadcastManager.getInstance(this).sendBroadcast(stopIntent)
        android.util.Log.d("OverlayService", "📡 SERVICE_STOPPED broadcast sent")
        
        // Stop OverlayService (self)
        stopSelf()
        android.util.Log.d("OverlayService", "✅ OverlayService stopped")
    }
    
    private fun showCloseZone() {
        if (closeZone != null) return
        
        val displayMetrics = resources.displayMetrics
        val screenWidth = displayMetrics.widthPixels
        
        closeZoneParams = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            200, // Height of close zone
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = android.view.Gravity.BOTTOM or android.view.Gravity.CENTER_HORIZONTAL
            y = 0 // Stick to bottom
        }
        
        closeZone = object : View(this) {
            override fun onDraw(canvas: android.graphics.Canvas) {
                super.onDraw(canvas)
                
                // Draw semi-transparent dark background
                val bgPaint = android.graphics.Paint().apply {
                    isAntiAlias = true
                    style = android.graphics.Paint.Style.FILL
                    color = Color.parseColor("#CC1A1A1A") // Dark gray with transparency
                }
                canvas.drawRect(0f, 0f, width.toFloat(), height.toFloat(), bgPaint)
                
                // Draw red delete zone in center
                val deleteZonePaint = android.graphics.Paint().apply {
                    isAntiAlias = true
                    style = android.graphics.Paint.Style.FILL
                    color = Color.parseColor("#FF5252") // Red
                }
                
                val centerX = width / 2f
                val circleRadius = 70f
                val circleY = height / 2f
                
                // Draw circle
                canvas.drawCircle(centerX, circleY, circleRadius, deleteZonePaint)
                
                // Draw trash icon
                val iconPaint = android.graphics.Paint().apply {
                    isAntiAlias = true
                    color = Color.WHITE
                    strokeWidth = 6f
                    style = android.graphics.Paint.Style.STROKE
                    strokeCap = android.graphics.Paint.Cap.ROUND
                }
                
                // Draw trash can body
                val trashWidth = 30f
                val trashHeight = 40f
                val trashTop = circleY - trashHeight / 2
                
                // Trash can body
                canvas.drawRect(
                    centerX - trashWidth/2, trashTop,
                    centerX + trashWidth/2, trashTop + trashHeight,
                    iconPaint
                )
                
                // Trash can lid
                canvas.drawRect(
                    centerX - trashWidth/2 - 5, trashTop - 5,
                    centerX + trashWidth/2 + 5, trashTop,
                    iconPaint
                )
                
                // Draw text
                val textPaint = android.graphics.Paint().apply {
                    isAntiAlias = true
                    color = Color.WHITE
                    textSize = 36f
                    textAlign = android.graphics.Paint.Align.CENTER
                    isFakeBoldText = true
                    typeface = android.graphics.Typeface.create(android.graphics.Typeface.DEFAULT, android.graphics.Typeface.BOLD)
                }
                
                canvas.drawText(
                    "Drop here to close",
                    centerX,
                    circleY + circleRadius + 50f,
                    textPaint
                )
            }
        }.apply {
            alpha = 0f // Start invisible
        }
        
        windowManager?.addView(closeZone, closeZoneParams)
        
        // Animate in
        closeZone?.animate()
            ?.alpha(1.0f)
            ?.setDuration(300)
            ?.start()
    }
    
    private fun updateCloseZoneHighlight(touchY: Float) {
        val inZone = isInCloseZone(touchY)
        
        closeZone?.let { zone ->
            // Animate highlight
            if (inZone) {
                zone.animate()
                    .scaleX(1.05f)
                    .scaleY(1.05f)
                    .setDuration(200)
                    .start()
            } else {
                zone.animate()
                    .scaleX(1.0f)
                    .scaleY(1.0f)
                    .setDuration(200)
                    .start()
            }
        }
    }
    
    private fun isInCloseZone(touchY: Float): Boolean {
        val displayMetrics = resources.displayMetrics
        val screenHeight = displayMetrics.heightPixels
        // Zone is bottom 200 pixels (height of close zone)
        return touchY > (screenHeight - 200)
    }
    
    private fun hideCloseZone() {
        closeZone?.let {
            // Animate out
            it.animate()
                ?.alpha(0f)
                ?.setDuration(200)
                ?.withEndAction {
                    windowManager?.removeView(it)
                    closeZone = null
                }
                ?.start()
        }
    }
    
    // showLoadingSpinner() ကို ပိုကောင်းအောင် ပြင်မယ်:
    private fun showLoadingSpinner() {
        floatingButton?.let { button ->
            val linearLayout = button as? LinearLayout
            if (linearLayout != null && linearLayout.childCount > 0) {
                val innerLayout = linearLayout.getChildAt(0) as? LinearLayout
                if (innerLayout != null) {
                    // Find icon container (FrameLayout)
                    for (i in 0 until innerLayout.childCount) {
                        val child = innerLayout.getChildAt(i)
                        if (child is FrameLayout) {
                            val iconContainer = child
                            if (iconContainer.childCount >= 2) {
                                val cameraIcon = iconContainer.getChildAt(0) as? ImageView
                                val loadingSpinner = iconContainer.getChildAt(1) as? ImageView
                            
                                // Hide camera icon
                                cameraIcon?.visibility = View.GONE
                            
                                // Show loading spinner
                                loadingSpinner?.visibility = View.VISIBLE
                            
                                // Rotation animation
                                val rotateAnimation = android.view.animation.RotateAnimation(
                                    0f, 360f,
                                    android.view.animation.Animation.RELATIVE_TO_SELF, 0.5f,
                                    android.view.animation.Animation.RELATIVE_TO_SELF, 0.5f
                                ).apply {
                                    duration = 800 // ✅ Smooth rotation
                                    repeatCount = android.view.animation.Animation.INFINITE
                                    interpolator = android.view.animation.LinearInterpolator()
                                }
                                loadingSpinner?.startAnimation(rotateAnimation)
                            
                                android.util.Log.d("OverlayService", "✅ Loading spinner shown")
                                break
                            }
                        }
                    }
                }
            }
        }
    }
    
    // hideLoadingSpinner() လည်း update လုပ်မယ်:
    private fun hideLoadingSpinner() {
        android.util.Log.d("OverlayService", "🛑 hideLoadingSpinner() called")
    
        floatingButton?.let { button ->
            val linearLayout = button as? LinearLayout
            if (linearLayout != null && linearLayout.childCount > 0) {
                val innerLayout = linearLayout.getChildAt(0) as? LinearLayout
                if (innerLayout != null) {
                    for (i in 0 until innerLayout.childCount) {
                        val child = innerLayout.getChildAt(i)
                        if (child is FrameLayout) {
                            val iconContainer = child
                            if (iconContainer.childCount >= 2) {
                                val cameraIcon = iconContainer.getChildAt(0) as? ImageView
                                val loadingSpinner = iconContainer.getChildAt(1) as? ImageView
                            
                                // Stop animation
                                loadingSpinner?.clearAnimation()
                            
                                // Show camera icon
                                cameraIcon?.visibility = View.VISIBLE
                                loadingSpinner?.visibility = View.GONE
                            
                                android.util.Log.d("OverlayService", "✅ Spinner hidden, camera icon shown")
                                return@let
                            }
                        }
                    }
                }
            }
        }
    
        android.util.Log.w("OverlayService", "⚠️ Could not find spinner views")
    }
    
    private fun showOverlay() {
        // ရှိပြီးသား overlay view ကိုပဲ ဖျက်မယ် (screenshot မဖျက်ဘူး)
        overlayView?.let {
            windowManager?.removeView(it)
            overlayView = null
            isOverlayShowing = false
        }
        
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT,
            WindowManager.LayoutParams.MATCH_PARENT,
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            else
                WindowManager.LayoutParams.TYPE_PHONE,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = android.view.Gravity.TOP or android.view.Gravity.START
        }
        
        overlayView = createOverlayView()
        windowManager?.addView(overlayView, params)
        isOverlayShowing = true
    }
    
    

    // ✅ UPDATED: createOverlayView with proper coordinate scaling
    private fun createOverlayView(): View {
        val mainContainer = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#CC000000"))
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        }

        val textContainer = FrameLayout(this).apply {
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        }

        // Get actual screen dimensions
        val displayMetrics = resources.displayMetrics
        val screenWidth = displayMetrics.widthPixels
        val screenHeight = displayMetrics.heightPixels
        
        android.util.Log.d("OverlayService", "📱 Screen dimensions: ${screenWidth}x${screenHeight}")
        android.util.Log.d("OverlayService", "📐 Screenshot dimensions: ${screenshotWidth}x${screenshotHeight}")
        
        // Calculate scale factors
        val scaleX = if (screenshotWidth > 0) screenWidth.toFloat() / screenshotWidth.toFloat() else 1f
        val scaleY = if (screenshotHeight > 0) screenHeight.toFloat() / screenshotHeight.toFloat() else 1f
        
        android.util.Log.d("OverlayService", "🔢 Scale factors: X=$scaleX, Y=$scaleY")

        // Sort by reading order if available
        val sortedTexts = recognizedTexts.sortedBy { it.readingOrder ?: 0 }

        sortedTexts.forEachIndexed { index, recognizedText ->
            // ✅ Scale the coordinates
            val scaledX = (recognizedText.x * scaleX).toInt()
            val scaledY = (recognizedText.y * scaleY).toInt()
            val scaledWidth = (recognizedText.width * scaleX).toInt()
            val scaledHeight = (recognizedText.height * scaleY).toInt()
            
            android.util.Log.d("OverlayService", 
                "  [$index] Original: (${recognizedText.x}, ${recognizedText.y}) → Scaled: ($scaledX, $scaledY)")
            
            val textCard = LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(12, 8, 12, 8)
            
                // Different colors for different bubble types
                val bgColor = when(recognizedText.bubbleType) {
                    "speech" -> "#E6000000"      // Black
                    "thought" -> "#E61976D2"     // Blue
                    "caption" -> "#E64CAF50"     // Green
                    "narration" -> "#E6FF9800"   // Orange
                    else -> "#E6000000"
                }
                
                background = android.graphics.drawable.GradientDrawable().apply {
                    setColor(Color.parseColor(bgColor))
                    cornerRadius = 8f
                    setStroke(2, Color.parseColor("#60FFFFFF"))
                }

                // ✅ Use scaled coordinates
                layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT
                ).apply {
                    leftMargin = scaledX
                    topMargin = scaledY
                    // Optionally limit size based on scaled dimensions
                    width = minOf(scaledWidth, screenWidth - scaledX - 20)
                }
            }

            // Myanmar translated text
            val translatedTextView = TextView(this).apply {
                text = recognizedText.text
                textSize = 16f
                setTextColor(Color.WHITE)
                setTypeface(null, android.graphics.Typeface.BOLD)
                gravity = android.view.Gravity.CENTER
                maxWidth = minOf(scaledWidth, screenWidth - scaledX - 40)
                
                // Shadow for readability
                setShadowLayer(4f, 2f, 2f, Color.BLACK)
            }
        
            if (!translatedTextView.text.isNullOrBlank()) {
                textCard.addView(translatedTextView)
                textContainer.addView(textCard)
            }
        }

        mainContainer.addView(textContainer)

        // Close button
        val closeButton = TextView(this).apply {
            text = "✕ Close"
            textSize = 16f
            setTextColor(Color.WHITE)
            setPadding(30, 20, 30, 20)
            background = android.graphics.drawable.GradientDrawable().apply {
                setColor(Color.parseColor("#F44336"))
                cornerRadius = 50f
            }
            gravity = android.view.Gravity.CENTER
            elevation = 8f
        
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT
            ).apply {
                gravity = android.view.Gravity.TOP or android.view.Gravity.END
                topMargin = 60
                rightMargin = 40
            }

            setOnClickListener { hideOverlay() }
        }
        mainContainer.addView(closeButton)

        return mainContainer
    }

    // Also update the RecognizedText data class
    data class RecognizedText(
        val text: String,          // Myanmar translated text (main display text)
        val original: String,      // Original source text
        val translated: String?,   // Same as text (for compatibility)
        val x: Int,
        val y: Int,
        val width: Int,
        val height: Int,
        val confidence: Double = 0.0,
        val language: String? = null,      // NEW: Detected language
        val bubbleType: String? = null,    // NEW: speech/thought/caption
        val readingOrder: Int? = null      // NEW: Reading sequence
    )

    // ✅ FIX 2: Update parseRecognizedTexts function
    private fun parseRecognizedTexts(json: String): List<RecognizedText> {
        val texts = mutableListOf<RecognizedText>()
        try {
            val jsonArray = JSONArray(json)
            for (i in 0 until jsonArray.length()) {
                val item = jsonArray.getJSONObject(i)
            
                // Gemini backend returns:
                // - "text": Myanmar translation (primary)
                // - "original": Source text
                val translatedText = item.optString("text", item.optString("translated", ""))
                val originalText = item.optString("original", "")
            
                texts.add(
                    RecognizedText(
                        text = translatedText,              // Myanmar (this is what we display)
                        original = originalText,            // Original for reference
                        translated = translatedText,        // Compatibility
                        x = item.getInt("x"),
                        y = item.getInt("y"),
                        width = item.getInt("width"),
                        height = item.getInt("height"),
                        confidence = item.optDouble("confidence", 0.0),
                        language = item.optString("language", null),
                        bubbleType = item.optString("bubbleType", null),
                        readingOrder = item.optInt("readingOrder", 0)
                    )
                )
            }
            android.util.Log.d("OverlayService", "✅ Parsed ${texts.size} texts from JSON")
        
            // Log each text for debugging
            texts.forEachIndexed { index, text ->
                android.util.Log.d("OverlayService", 
                    "  [$index] \"${text.original}\" → \"${text.text}\" @ (${text.x}, ${text.y}) [${text.language}]")
            }
        } catch (e: Exception) {
            android.util.Log.e("OverlayService", "❌ Error parsing texts: ${e.message}")
            e.printStackTrace()
        }
        return texts
    }
    
    private var currentScreenshotPath: String? = null  // Track current screenshot
    
    private fun hideOverlay() {
        overlayView?.let {
            windowManager?.removeView(it)
            overlayView = null
            isOverlayShowing = false
        }
        
        // Delete screenshot file when overlay closes
        currentScreenshotPath?.let { path ->
            try {
                val file = File(path)
                if (file.exists()) {
                    val deleted = file.delete()
                    if (deleted) {
                        android.util.Log.d("OverlayService", "🗑️ Screenshot deleted: $path")
                    } else {
                        android.util.Log.e("OverlayService", "❌ Failed to delete screenshot: $path")
                    }
                }
                currentScreenshotPath = null
            } catch (e: Exception) {
                android.util.Log.e("OverlayService", "❌ Error deleting screenshot: ${e.message}")
            }
        }
    }
    
    private fun hideFloatingButton() {
        floatingButton?.let {
            windowManager?.removeView(it)
            floatingButton = null
        }
    }
    
    override fun onDestroy() {
        hideOverlay()
        hideCloseZone()
        hideFloatingButton()
        super.onDestroy()
    }
}