package com.dots365.dots365

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.app.NotificationManager
import android.app.NotificationChannel
import android.os.Build
import androidx.core.app.NotificationCompat

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val notificationManager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel("daily_reminder", "Daily Reminder", NotificationManager.IMPORTANCE_LOW)
            notificationManager.createNotificationChannel(channel)
        }
        
        // Ensure R class is imported or accessible. 
        // using package name R is automatic usually.
        
        val notification = NotificationCompat.Builder(context, "daily_reminder")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("365 Dots")
            .setContentText("Finish today before midnight.")
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setAutoCancel(true)
            .build()
            
        notificationManager.notify(1, notification)
    }
}
