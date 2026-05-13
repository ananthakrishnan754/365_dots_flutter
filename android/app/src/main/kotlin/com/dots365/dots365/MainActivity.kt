package com.dots365.dots365

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val CHANNEL = "com.dots365.dots365/wallpaper"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "updateWallpaper") {
                val intent = Intent("com.dots365.dots365.UPDATE_WALLPAPER")
                intent.setPackage(packageName)
                
                val pill = call.argument<Double>("pill_position")
                if (pill != null) intent.putExtra("pill_position", pill.toFloat())
                
                val grid = call.argument<Double>("grid_position")
                if (grid != null) intent.putExtra("grid_position", grid.toFloat())
                
                sendBroadcast(intent)
                result.success(null)
            } else if (call.method == "scheduleNotification") {
                scheduleAlarm()
                result.success(null)
            } else if (call.method == "setWallpaper") {
                val pill = call.argument<Double>("pill_position")?.toFloat()
                val grid = call.argument<Double>("grid_position")?.toFloat()
                setWallpaper(pill, grid)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }
    
    private fun setWallpaper(pill: Float?, grid: Float?) {
        // Force sync save to SharedPreferences before opening chooser
        // This ensures the Preview Engine reads the latest data immediately
        if (pill != null || grid != null) {
            val prefs = getSharedPreferences("FlutterSharedPreferences", android.content.Context.MODE_PRIVATE)
            val editor = prefs.edit()
            if (pill != null) editor.putFloat("flutter.pill_position", pill)
            if (grid != null) editor.putFloat("flutter.grid_position", grid)
            editor.commit() // BLOCKING COMMIT to ensure file is written
        }
        
        try {
            val intent = Intent(android.app.WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER)
            intent.putExtra(android.app.WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT, 
                android.content.ComponentName(this, DotsWallpaperService::class.java))
            startActivity(intent)
        } catch (e: Exception) {
            // Fallback for older devices or if specific intent fails
             val intent = Intent(android.app.WallpaperManager.ACTION_LIVE_WALLPAPER_CHOOSER)
             startActivity(intent)
        }
    }
    
    private fun scheduleAlarm() {
        val alarmManager = getSystemService(android.content.Context.ALARM_SERVICE) as android.app.AlarmManager
        val intent = Intent(this, AlarmReceiver::class.java)
        val pendingIntent = android.app.PendingIntent.getBroadcast(
            this, 
            0, 
            intent, 
            android.app.PendingIntent.FLAG_IMMUTABLE or android.app.PendingIntent.FLAG_UPDATE_CURRENT
        )
        
        val calendar = java.util.Calendar.getInstance()
        calendar.set(java.util.Calendar.HOUR_OF_DAY, 20)
        calendar.set(java.util.Calendar.MINUTE, 0)
        calendar.set(java.util.Calendar.SECOND, 0)
        
        if (calendar.timeInMillis < System.currentTimeMillis()) {
            calendar.add(java.util.Calendar.DAY_OF_YEAR, 1)
        }
        
        // Use set() which is inexact on Android 12+ unless permission is granted.
        // This avoids the SecurityException while still providing a notification roughly at the time.
        // For a gentle reminder, this is acceptable and follows battery-safe principles.
        try {
            if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.M) {
                 // Try setAndAllowWhileIdle for doze support, but this might still require exact permission if interpreted strictly?
                 // Actually setAndAllowWhileIdle does NOT require permission if it's not "Exact".
                 // BUT setExactAndAllowWhileIdle DOES.
                 // Let's use setAndAllowWhileIdle if possible, or just set.
                 alarmManager.setAndAllowWhileIdle(android.app.AlarmManager.RTC_WAKEUP, calendar.timeInMillis, pendingIntent)
            } else {
                 alarmManager.set(android.app.AlarmManager.RTC_WAKEUP, calendar.timeInMillis, pendingIntent)
            }
        } catch (e: SecurityException) {
            // Fallback to standard set if even that fails (unlikely for inexact) or if permissions are weird.
            // Inexact delivery.
            try {
                alarmManager.set(android.app.AlarmManager.RTC_WAKEUP, calendar.timeInMillis, pendingIntent)
            } catch (e2: Exception) {
                e2.printStackTrace()
            }
        }
    }
}
