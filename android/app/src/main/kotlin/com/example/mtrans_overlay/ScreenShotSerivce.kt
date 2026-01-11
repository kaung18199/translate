package com.example.mtrans_overlay

import android.app.*
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.IBinder
import android.util.DisplayMetrics
import android.view.WindowManager
import androidx.core.app.NotificationCompat
import androidx.localbroadcastmanager.content.LocalBroadcastManager
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer

class ScreenshotService : Service() {
    
    private var mediaProjection: MediaProjection? = null
    private var imageReader: ImageReader? = null
    private var virtualDisplay: VirtualDisplay? = null
    
    companion object {
        private const val NOTIFICATION_ID = 2
        private const val CHANNEL_ID = "screenshot_channel"
        const val ACTION_START = "ACTION_START_SCREENSHOT"
        const val ACTION_CAPTURE_AGAIN = "ACTION_CAPTURE_AGAIN"
        const val ACTION_STOP = "ACTION_STOP_SCREENSHOT"
        const val EXTRA_RESULT_CODE = "EXTRA_RESULT_CODE"
        const val EXTRA_RESULT_DATA = "EXTRA_RESULT_DATA"
    }
    
    override fun onCreate() {
        super.onCreate()
        android.util.Log.d("ScreenshotService", "📸 Service created")
        createNotificationChannel()
        startForeground(NOTIFICATION_ID, createNotification())
    }
    
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        android.util.Log.d("ScreenshotService", "📸 onStartCommand: ${intent?.action}")
        
        when (intent?.action) {
            ACTION_START -> {
                val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, 0)
                val data: Intent? = intent.getParcelableExtra(EXTRA_RESULT_DATA)
                
                android.util.Log.d("ScreenshotService", "ResultCode: $resultCode, Data: $data")
                
                if (data != null) {
                    android.util.Log.d("ScreenshotService", "✅ Starting screenshot capture...")
                    startScreenshot(resultCode, data)
                } else {
                    android.util.Log.e("ScreenshotService", "❌ No data provided!")
                    stopSelf()
                }
            }
            
            ACTION_CAPTURE_AGAIN -> {
                android.util.Log.d("ScreenshotService", "🔄 Reusing existing MediaProjection...")
                if (mediaProjection != null) {
                    android.util.Log.d("ScreenshotService", "✅ MediaProjection exists, capturing...")
                    captureScreenshot()
                } else {
                    android.util.Log.e("ScreenshotService", "❌ MediaProjection lost, need new permission")
                    stopSelf()
                }
            }
            
            ACTION_STOP -> {
                android.util.Log.d("ScreenshotService", "⏹️ Stopping screenshot service")
                stopScreenshot()
                stopSelf()
            }
        }
        return START_STICKY
    }
    
    override fun onBind(intent: Intent?): IBinder? = null
    
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Screenshot Service",
                NotificationManager.IMPORTANCE_LOW
            )
            val notificationManager = getSystemService(NotificationManager::class.java)
            notificationManager.createNotificationChannel(channel)
        }
    }
    
    private fun createNotification(): Notification {
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle("MTrans")
            .setContentText("Screenshot ready")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .build()
    }
    
    private fun startScreenshot(resultCode: Int, data: Intent) {
        android.util.Log.d("ScreenshotService", "🎬 startScreenshot() - initializing MediaProjection")
        
        val projectionManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
        mediaProjection = projectionManager.getMediaProjection(resultCode, data)
        
        android.util.Log.d("ScreenshotService", "MediaProjection: $mediaProjection")
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            mediaProjection?.registerCallback(object : MediaProjection.Callback() {
                override fun onStop() {
                    android.util.Log.d("ScreenshotService", "📴 MediaProjection stopped")
                }
            }, null)
            android.util.Log.d("ScreenshotService", "✅ MediaProjection callback registered")
        }
        
        val windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val metrics = DisplayMetrics()
        windowManager.defaultDisplay.getMetrics(metrics)
        
        val width = metrics.widthPixels
        val height = metrics.heightPixels
        val density = metrics.densityDpi
        
        android.util.Log.d("ScreenshotService", "Screen: ${width}x$height, density: $density")
        
        imageReader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        
        android.util.Log.d("ScreenshotService", "✅ MediaProjection ready. Service running.")
    }
    
    private fun captureScreenshot() {
        android.util.Log.d("ScreenshotService", "📷 captureScreenshot() called")
        
        // Create VirtualDisplay if needed
        if (virtualDisplay == null && mediaProjection != null) {
            android.util.Log.d("ScreenshotService", "🔄 Creating VirtualDisplay...")
            
            val windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
            val metrics = DisplayMetrics()
            windowManager.defaultDisplay.getMetrics(metrics)
            
            val width = metrics.widthPixels
            val height = metrics.heightPixels
            val density = metrics.densityDpi
            
            virtualDisplay = mediaProjection?.createVirtualDisplay(
                "ScreenCapture",
                width, height, density,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                imageReader?.surface, null, null
            )
            
            android.util.Log.d("ScreenshotService", "✅ VirtualDisplay created")
            
            // ⚡ OPTIMIZED: 500ms → 100ms (5x faster!)
            android.os.Handler(android.os.Looper.getMainLooper()).postDelayed({
                android.util.Log.d("ScreenshotService", "⏰ Capturing now...")
                doCapture()
            }, 100) // ✅ Reduced from 500ms
            return
        }
        
        android.util.Log.d("ScreenshotService", "♻️ Reusing VirtualDisplay")
        doCapture()
    }
    
    private fun doCapture() {
        android.util.Log.d("ScreenshotService", "📷 doCapture() called")
        
        try {
            val image: Image? = imageReader?.acquireLatestImage()
            
            android.util.Log.d("ScreenshotService", "Image acquired: $image")
            
            if (image != null) {
                android.util.Log.d("ScreenshotService", "✅ Processing image...")
                
                val planes = image.planes
                val buffer: ByteBuffer = planes[0].buffer
                val pixelStride = planes[0].pixelStride
                val rowStride = planes[0].rowStride
                val rowPadding = rowStride - pixelStride * image.width
                
                var bitmap = Bitmap.createBitmap(
                    image.width + rowPadding / pixelStride,
                    image.height,
                    Bitmap.Config.ARGB_8888
                )
                bitmap.copyPixelsFromBuffer(buffer)
                
                // ⚡ OPTIMIZED: Scale down image for faster upload (2x faster!)
                val scaledBitmap = Bitmap.createScaledBitmap(
                    bitmap,
                    bitmap.width / 2,   // ✅ Half size
                    bitmap.height / 2,
                    true
                )
                bitmap.recycle() // Free memory
                bitmap = scaledBitmap
                
                android.util.Log.d("ScreenshotService", "Bitmap scaled: ${bitmap.width}x${bitmap.height}")
                
                // ⚡ OPTIMIZED: JPEG instead of PNG (3x faster compression!)
                val file = File(cacheDir, "screenshot.jpg") // ✅ Changed to .jpg
                FileOutputStream(file).use { out ->
                    bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out) // ✅ JPEG 85%
                }
                
                bitmap.recycle() // Free memory
                
                android.util.Log.d("ScreenshotService", "✅ Screenshot saved: ${file.absolutePath}")
                
                image.close()
                
                // Send broadcast
                val intent = Intent("com.example.mtrans_overlay.SCREENSHOT_READY")
                intent.putExtra("screenshot_path", file.absolutePath)
                LocalBroadcastManager.getInstance(this).sendBroadcast(intent)
                
                android.util.Log.d("ScreenshotService", "📡 Broadcast sent: ${file.absolutePath}")
                
                android.util.Log.d("ScreenshotService", "✅ Screenshot done, VirtualDisplay kept for reuse")
            } else {
                android.util.Log.e("ScreenshotService", "❌ Image is null!")
                stopScreenshot()
                stopSelf()
            }
        } catch (e: Exception) {
            android.util.Log.e("ScreenshotService", "❌ Error: ${e.message}", e)
            e.printStackTrace()
            stopScreenshot()
            stopSelf()
        }
    }
    
    private fun stopScreenshot() {
        android.util.Log.d("ScreenshotService", "🛑 stopScreenshot()")
        virtualDisplay?.release()
        imageReader?.close()
        mediaProjection?.stop()
        
        virtualDisplay = null
        imageReader = null
        mediaProjection = null
    }
    
    override fun onDestroy() {
        android.util.Log.d("ScreenshotService", "💀 Service destroyed")
        stopScreenshot()
        super.onDestroy()
    }
}