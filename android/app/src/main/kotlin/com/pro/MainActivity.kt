package com.docya.pro

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }

        val manager =
            getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val consultaSoundUri = Uri.parse("android.resource://$packageName/raw/docya_alert")
        val consultaAudioAttributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val consultaChannel = NotificationChannel(
            "docya_consultas_v2",
            "DocYa Consultas",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Notificaciones de consultas entrantes de DocYa"
            enableVibration(true)
            setSound(consultaSoundUri, consultaAudioAttributes)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }

        val backgroundChannel = NotificationChannel(
            "docya_background",
            "DocYa Servicio Activo",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Notificación persistente del servicio DocYa"
        }

        manager.createNotificationChannel(consultaChannel)
        manager.createNotificationChannel(backgroundChannel)
    }
}
