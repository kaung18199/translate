package com.example.mtrans_overlay

import android.app.Activity
import android.content.*
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.localbroadcastmanager.content.LocalBroadcastManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "mtrans.overlay/native"
    private val EVENT_CHANNEL = "mtrans.overlay/ocr_events"
    private val OVERLAY_PERMISSION_REQUEST_CODE = 1234
    private val SCREENSHOT_PERMISSION_REQUEST_CODE = 5678
    private val REQUEST_CODE_SCREENSHOT = 9999  // For per-screenshot permission
    
    private var ocrEventSink: EventChannel.EventSink? = null
    private var screenshotResultCode: Int = 0
    private var screenshotResultData: Intent? = null
    
    private var receiversRegistered = false
    
    // Screenshot ready broadcast receiver
    private val screenshotBroadcastReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            android.util.Log.d("MainActivity", "📨 Broadcast received: ${intent?.action}")
            if (intent?.action == "com.example.mtrans_overlay.SCREENSHOT_READY") {
                val screenshotPath = intent.getStringExtra("screenshot_path")
                android.util.Log.d("MainActivity", "📸 Screenshot path: $screenshotPath")
                ocrEventSink?.success(mapOf(
                    "type" to "screenshot_ready", 
                    "path" to screenshotPath
                ))
            }
        }
    }
    
    // Screenshot trigger broadcast receiver
    private val screenshotTriggerReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            android.util.Log.d("MainActivity", "🎯 Broadcast received: ${intent?.action}")
            if (intent?.action == "com.example.mtrans_overlay.TRIGGER_SCREENSHOT") {
                android.util.Log.d("MainActivity", "📸 Triggering screenshot capture...")
                
                // Just trigger the service - it will handle permission
                if (screenshotResultData != null) {
                    val serviceIntent = Intent(this@MainActivity, ScreenshotService::class.java).apply {
                        action = ScreenshotService.ACTION_CAPTURE_AGAIN
                    }
                    
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(serviceIntent)
                    } else {
                        startService(serviceIntent)
                    }
                    android.util.Log.d("MainActivity", "✅ Screenshot service triggered")
                } else {
                    android.util.Log.e("MainActivity", "❌ No permission - app needs restart")
                }
            }
        }
    }
    
    // Service stopped broadcast receiver
    private val serviceStoppedReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            android.util.Log.d("MainActivity", "🛑 Broadcast received: ${intent?.action}")
            if (intent?.action == "com.example.mtrans_overlay.SERVICE_STOPPED") {
                android.util.Log.d("MainActivity", "📢 Services stopped, notifying Flutter...")
                ocrEventSink?.success(mapOf("type" to "service_stopped"))
            }
        }
    }
    
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        android.util.Log.d("MainActivity", "📱 MainActivity onCreate()")
        
        // Register broadcast receivers immediately on app start
        registerBroadcastReceivers()
    }
    
    override fun onResume() {
        super.onResume()
        android.util.Log.d("MainActivity", "▶️ MainActivity onResume()")
        android.util.Log.d("MainActivity", "🔍 Force checking receivers...")
        
        // Force unregister first
        try {
            if (receiversRegistered) {
                android.util.Log.d("MainActivity", "🗑️ Unregistering old receivers...")
                unregisterReceiver(screenshotBroadcastReceiver)
                unregisterReceiver(screenshotTriggerReceiver)
                receiversRegistered = false
                android.util.Log.d("MainActivity", "✅ Old receivers unregistered")
            }
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "⚠️ Error unregistering: ${e.message}")
            receiversRegistered = false
        }
        
        // Now register fresh
        registerBroadcastReceivers()
    }
    
    private fun registerBroadcastReceivers() {
        android.util.Log.d("MainActivity", "🔍 registerBroadcastReceivers() called")
        android.util.Log.d("MainActivity", "📊 receiversRegistered = $receiversRegistered")
        
        try {
            // Force unregister from LOCAL broadcast manager first
            try {
                LocalBroadcastManager.getInstance(this).unregisterReceiver(screenshotBroadcastReceiver)
                android.util.Log.d("MainActivity", "🗑️ Unregistered screenshot receiver")
            } catch (e: IllegalArgumentException) {
                // Not registered, that's ok
            }
            
            try {
                LocalBroadcastManager.getInstance(this).unregisterReceiver(screenshotTriggerReceiver)
                android.util.Log.d("MainActivity", "🗑️ Unregistered trigger receiver")
            } catch (e: IllegalArgumentException) {
                // Not registered, that's ok
            }
            
            try {
                LocalBroadcastManager.getInstance(this).unregisterReceiver(serviceStoppedReceiver)
                android.util.Log.d("MainActivity", "🗑️ Unregistered service stopped receiver")
            } catch (e: IllegalArgumentException) {
                // Not registered, that's ok
            }
            
            // Register with LOCAL broadcast manager (app-internal only)
            val screenshotFilter = IntentFilter("com.example.mtrans_overlay.SCREENSHOT_READY")
            val triggerFilter = IntentFilter("com.example.mtrans_overlay.TRIGGER_SCREENSHOT")
            val serviceStoppedFilter = IntentFilter("com.example.mtrans_overlay.SERVICE_STOPPED")
            
            LocalBroadcastManager.getInstance(this).registerReceiver(
                screenshotBroadcastReceiver, 
                screenshotFilter
            )
            android.util.Log.d("MainActivity", "✅ LOCAL Screenshot ready receiver registered")
            
            LocalBroadcastManager.getInstance(this).registerReceiver(
                screenshotTriggerReceiver, 
                triggerFilter
            )
            android.util.Log.d("MainActivity", "✅ LOCAL Screenshot trigger receiver registered")
            
            LocalBroadcastManager.getInstance(this).registerReceiver(
                serviceStoppedReceiver,
                serviceStoppedFilter
            )
            android.util.Log.d("MainActivity", "✅ LOCAL Service stopped receiver registered")
            
            receiversRegistered = true
            android.util.Log.d("MainActivity", "🎉 All LOCAL receivers registered successfully!")
            
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "❌ Failed to register receivers: ${e.message}", e)
            e.printStackTrace()
        }
    }
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        android.util.Log.d("MainActivity", "⚙️ Configuring Flutter engine...")
        
        // Method Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        result.success(Settings.canDrawOverlays(this))
                    } else {
                        result.success(true)
                    }
                }
                
                "requestOverlayPermission" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        if (!Settings.canDrawOverlays(this)) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            )
                            startActivityForResult(intent, OVERLAY_PERMISSION_REQUEST_CODE)
                            result.success(null)
                        } else {
                            result.success(true)
                        }
                    } else {
                        result.success(true)
                    }
                }
                
                "requestScreenshotPermission" -> {
                    val projectionManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                    startActivityForResult(projectionManager.createScreenCaptureIntent(), SCREENSHOT_PERMISSION_REQUEST_CODE)
                    result.success(null)
                }
                
                "startOverlayService" -> {
                    val intent = Intent(this, OverlayService::class.java).apply {
                        action = OverlayService.ACTION_SHOW_BUTTON
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(true)
                }
                
                "stopOverlayService" -> {
                    val intent = Intent(this, OverlayService::class.java)
                    stopService(intent)
                    result.success(true)
                }

                // ✅ NEW: Hide loading spinner command
                "hideLoadingSpinner" -> {
                    android.util.Log.d("MainActivity", "🛑 hideLoadingSpinner called from Flutter")
                    val intent = Intent(this, OverlayService::class.java).apply {
                        action = OverlayService.ACTION_HIDE_SPINNER
                    }
                    startService(intent)
                    result.success(true)
                }
                
                "updateOverlay" -> {
                    // Backend က ရလာတဲ့ text + position data + screenshot path
                    val recognizedTextsJson = call.argument<String>("recognizedTexts") ?: ""
                    val screenshotPath = call.argument<String>("screenshotPath") ?: ""
                    
                    val intent = Intent(this, OverlayService::class.java).apply {
                        action = OverlayService.ACTION_UPDATE_OVERLAY
                        putExtra(OverlayService.EXTRA_RECOGNIZED_TEXTS, recognizedTextsJson)
                        putExtra(OverlayService.EXTRA_SCREENSHOT_PATH, screenshotPath)
                    }
                    startService(intent)
                    result.success(true)
                }
                
                else -> result.notImplemented()
            }
        }
        
        // Event Channel
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    android.util.Log.d("MainActivity", "🎧 EventChannel listener attached")
                    ocrEventSink = events
                    
                    // Ensure receivers are registered
                    if (!receiversRegistered) {
                        registerBroadcastReceivers()
                    }
                }
                
                override fun onCancel(arguments: Any?) {
                    android.util.Log.d("MainActivity", "⏹️ EventChannel listener detached")
                    ocrEventSink = null
                }
            }
        )
    }
    
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        
        if (requestCode == SCREENSHOT_PERMISSION_REQUEST_CODE) {
            if (resultCode == Activity.RESULT_OK && data != null) {
                screenshotResultCode = resultCode
                screenshotResultData = data
                android.util.Log.d("MainActivity", "✅ Screenshot permission granted (initial)")
                
                // Start service immediately with permission
                val intent = Intent(this, ScreenshotService::class.java).apply {
                    action = ScreenshotService.ACTION_START
                    putExtra(ScreenshotService.EXTRA_RESULT_CODE, resultCode)
                    putExtra(ScreenshotService.EXTRA_RESULT_DATA, data)
                }
                
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    startForegroundService(intent)
                } else {
                    startService(intent)
                }
                
                android.util.Log.d("MainActivity", "✅ ScreenshotService started and will stay running")
                ocrEventSink?.success(mapOf("type" to "screenshot_permission_granted"))
            } else {
                android.util.Log.d("MainActivity", "❌ Screenshot permission denied")
                ocrEventSink?.success(mapOf("type" to "screenshot_permission_denied"))
            }
        }
    }
    
    override fun onDestroy() {
        android.util.Log.d("MainActivity", "💀 MainActivity onDestroy()")
        try {
            if (receiversRegistered) {
                LocalBroadcastManager.getInstance(this).unregisterReceiver(screenshotBroadcastReceiver)
                LocalBroadcastManager.getInstance(this).unregisterReceiver(screenshotTriggerReceiver)
                LocalBroadcastManager.getInstance(this).unregisterReceiver(serviceStoppedReceiver)
                android.util.Log.d("MainActivity", "✅ LOCAL Broadcast receivers unregistered")
                receiversRegistered = false
            }
        } catch (e: Exception) {
            android.util.Log.e("MainActivity", "⚠️ Error unregistering receivers: ${e.message}")
        }
        super.onDestroy()
    }
}