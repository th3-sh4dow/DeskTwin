package com.bicky.bickysync

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.webkit.MimeTypeMap
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.atomic.AtomicInteger

class MainActivity : FlutterActivity() {
    private val fileChannelName = "com.bicky.bickysync/files"
    private val notifyChannelId = "bickysync_transfers"
    private val nextNotifId = AtomicInteger(60000)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureTransferNotificationChannel()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fileChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openFile" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success("Invalid file path")
                            return@setMethodCallHandler
                        }
                        result.success(openLocalFile(path))
                    }
                    "openFolder" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.success("Invalid folder path")
                            return@setMethodCallHandler
                        }
                        result.success(openLocalFolder(path))
                    }
                    "notifyFileReceived" -> {
                        val fileName = call.argument<String>("fileName") ?: "File"
                        val filePath = call.argument<String>("path") ?: ""
                        val peerName = call.argument<String>("peerName") ?: "Device"
                        val sizeText = call.argument<String>("sizeText") ?: ""
                        showFileReceivedNotification(fileName, filePath, peerName, sizeText)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun ensureTransferNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = manager.getNotificationChannel(notifyChannelId)
            if (existing == null) {
                val channel = NotificationChannel(
                    notifyChannelId,
                    "Received Files",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Alerts you when a file arrives from your paired device."
                    enableVibration(true)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun showFileReceivedNotification(
        fileName: String,
        filePath: String,
        peerName: String,
        sizeText: String
    ) {
        try {
            ensureTransferNotificationChannel()
            val file = File(filePath)
            val contentIntent: PendingIntent? = if (file.exists()) {
                val uri: Uri = FileProvider.getUriForFile(
                    this,
                    "${applicationContext.packageName}.fileprovider",
                    file
                )
                val ext = file.extension.lowercase()
                val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
                val viewIntent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, mime)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                PendingIntent.getActivity(
                    this,
                    nextNotifId.get(),
                    viewIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            } else {
                packageManager.getLaunchIntentForPackage(packageName)?.let { launch ->
                    PendingIntent.getActivity(
                        this,
                        nextNotifId.get(),
                        launch,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                }
            }

            val body = if (sizeText.isNotEmpty()) {
                "$sizeText from $peerName · Tap to open"
            } else {
                "From $peerName · Tap to open"
            }

            val notification = NotificationCompat.Builder(this, notifyChannelId)
                .setSmallIcon(applicationInfo.icon)
                .setContentTitle("Received $fileName")
                .setContentText(body)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(contentIntent)
                .build()

            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            manager.notify(nextNotifId.incrementAndGet(), notification)
        } catch (_: Exception) {
            // Never crash UI if OS blocks notification posting.
        }
    }

    private fun openLocalFile(path: String): String? {
        val file = File(path)
        if (!file.exists()) return "File not found (may have been moved or deleted)"
        return try {
            val uri: Uri = FileProvider.getUriForFile(
                this,
                "${applicationContext.packageName}.fileprovider",
                file
            )
            val ext = file.extension.lowercase()
            val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: "*/*"
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, mime)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(Intent.createChooser(intent, "Open with"))
            null
        } catch (_: ActivityNotFoundException) {
            "No app found to open this file type"
        } catch (e: Exception) {
            e.message ?: "Could not open file"
        }
    }

    private fun openLocalFolder(path: String): String? {
        return try {
            val uri = Uri.parse(
                "content://com.android.externalstorage.documents/document/primary%3ADownload%2FBickySync"
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "vnd.android.document/directory")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            try {
                startActivity(intent)
            } catch (_: Exception) {
                val fallback = Intent(Intent.ACTION_GET_CONTENT).apply {
                    setDataAndType(Uri.fromFile(File(path)), "*/*")
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(Intent.createChooser(fallback, "Open Downloads"))
            }
            null
        } catch (_: Exception) {
            "Open Files app → Downloads → BickySync"
        }
    }
}
