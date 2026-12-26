package com.bicky.bickysync

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.provider.Settings
import android.util.DisplayMetrics
import android.webkit.MimeTypeMap
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.atomic.AtomicInteger

class MainActivity : FlutterActivity() {
    private val fileChannelName = "com.bicky.bickysync/files"
    private val remoteChannelName = "com.bicky.bickysync/remote"
    private val remoteFramesChannelName = "com.bicky.bickysync/remote_frames"
    private val notifyChannelId = "bickysync_transfers"
    private val nextNotifId = AtomicInteger(60000)
    private val captureRequestCode = 53321

    private var pendingCaptureResult: MethodChannel.Result? = null
    private var captureMaxWidth = 540
    private var captureQuality = 48
    private var captureIntervalMs = 110L
    private var lastFrameSentAt = 0L

    private var projectionManager: MediaProjectionManager? = null
    private var mediaProjection: MediaProjection? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var captureThread: HandlerThread? = null
    private var captureHandler: Handler? = null
    private var frameEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ensureTransferNotificationChannel()
        projectionManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager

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
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.success("Invalid URL")
                            return@setMethodCallHandler
                        }
                        try {
                            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(null)
                        } catch (e: Exception) {
                            result.success("Could not open link: ${e.message}")
                        }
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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, remoteChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "moveToBackground" -> {
                        moveTaskToBack(true)
                        result.success(true)
                    }
                    "isAccessibilityEnabled" -> {
                        result.success(BickySyncRemoteService.isEnabled)
                    }
                    "openAccessibilitySettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }
                    "startCapture" -> {
                        val newMaxWidth = (call.argument<Int>("maxWidth") ?: 720).coerceIn(320, 1440)
                        val newQuality = (call.argument<Int>("quality") ?: 72).coerceIn(25, 92)
                        val fps = (call.argument<Int>("fps") ?: 20).coerceIn(2, 30)
                        val widthChanged = newMaxWidth != captureMaxWidth
                        captureMaxWidth = newMaxWidth
                        captureQuality = newQuality
                        captureIntervalMs = (1000L / fps)
                        if (mediaProjection != null) {
                            if (widthChanged) {
                                reconfigureProjectionSize()
                            }
                            result.success(true)
                            return@setMethodCallHandler
                        }
                        pendingCaptureResult = result
                        val intent = projectionManager?.createScreenCaptureIntent()
                        if (intent != null) {
                            startActivityForResult(intent, captureRequestCode)
                        } else {
                            pendingCaptureResult = null
                            result.success(false)
                        }
                    }
                    "stopCapture" -> {
                        stopScreenCapture()
                        result.success(true)
                    }
                    "injectInput" -> {
                        val svc = BickySyncRemoteService.instance
                        if (svc == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val action = call.argument<String>("action") ?: ""
                        val ok = when (action) {
                            "tap" -> svc.performTap(
                                call.argument<Double>("x") ?: 0.5,
                                call.argument<Double>("y") ?: 0.5
                            )
                            "swipe" -> svc.performSwipe(
                                call.argument<Double>("x") ?: 0.5,
                                call.argument<Double>("y") ?: 0.5,
                                call.argument<Double>("x2") ?: 0.5,
                                call.argument<Double>("y2") ?: 0.5
                            )
                            "key" -> svc.performKey(call.argument<String>("key") ?: "")
                            else -> false
                        }
                        result.success(ok)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, remoteFramesChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    frameEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    frameEventSink = null
                }
            })
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != captureRequestCode) return
        val pending = pendingCaptureResult
        pendingCaptureResult = null

        if (resultCode != Activity.RESULT_OK || data == null) {
            pending?.success(false)
            return
        }

        // Android 14+ requires starting mediaProjection FGS BEFORE getMediaProjection().
        val fgsIntent = Intent(this, ScreenCaptureService::class.java).apply {
            action = ScreenCaptureService.ACTION_START
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(fgsIntent)
        } else {
            startService(fgsIntent)
        }

        Handler(mainLooper).postDelayed({
            try {
                val proj = projectionManager?.getMediaProjection(resultCode, data)
                if (proj == null) {
                    pending?.success(false)
                    return@postDelayed
                }
                startProjectionPipeline(proj)
                pending?.success(true)
            } catch (_: Exception) {
                stopScreenCapture()
                pending?.success(false)
            }
        }, 180)
    }

    private fun getRealScreenMetrics(): Pair<Int, Int> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = windowManager.maximumWindowMetrics.bounds
            Pair(bounds.width(), bounds.height())
        } else {
            val dm = DisplayMetrics()
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay.getRealMetrics(dm)
            Pair(dm.widthPixels, dm.heightPixels)
        }
    }

    private fun startProjectionPipeline(proj: MediaProjection) {
        stopScreenCapture()
        mediaProjection = proj
        proj.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() {
                stopScreenCapture()
            }
        }, Handler(mainLooper))

        val dm: DisplayMetrics = resources.displayMetrics
        val (srcW, srcH) = getRealScreenMetrics()
        val scale = if (srcW > captureMaxWidth) captureMaxWidth.toFloat() / srcW else 1f
        val dstW = (srcW * scale).toInt().coerceAtLeast(160)
        val dstH = (srcH * scale).toInt().coerceAtLeast(160)

        captureThread = HandlerThread("bickysync_capture").apply { start() }
        captureHandler = Handler(captureThread!!.looper)

        val reader = createFrameReader(dstW, dstH)
        imageReader = reader

        virtualDisplay = proj.createVirtualDisplay(
            "BickySyncRemote",
            dstW,
            dstH,
            dm.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            reader.surface,
            null,
            captureHandler
        )
    }

    private fun reconfigureProjectionSize() {
        val vd = virtualDisplay ?: return
        val dm: DisplayMetrics = resources.displayMetrics
        val (srcW, srcH) = getRealScreenMetrics()
        val scale = if (srcW > captureMaxWidth) captureMaxWidth.toFloat() / srcW else 1f
        val dstW = (srcW * scale).toInt().coerceAtLeast(160)
        val dstH = (srcH * scale).toInt().coerceAtLeast(160)
        val oldReader = imageReader
        val newReader = createFrameReader(dstW, dstH)
        imageReader = newReader
        try {
            vd.resize(dstW, dstH, dm.densityDpi)
            vd.setSurface(newReader.surface)
        } catch (_: Exception) {}
        try {
            oldReader?.close()
        } catch (_: Exception) {}
    }

    private fun createFrameReader(dstW: Int, dstH: Int): ImageReader {
        val reader = ImageReader.newInstance(dstW, dstH, PixelFormat.RGBA_8888, 2)
        reader.setOnImageAvailableListener({ r ->
            val img = try {
                r.acquireLatestImage()
            } catch (_: Exception) {
                null
            } ?: return@setOnImageAvailableListener

            try {
                val now = System.currentTimeMillis()
                if (now - lastFrameSentAt < captureIntervalMs || frameEventSink == null) {
                    return@setOnImageAvailableListener
                }
                lastFrameSentAt = now

                val plane = img.planes[0]
                val buffer = plane.buffer
                val pixelStride = plane.pixelStride
                val rowStride = plane.rowStride
                val rowPadding = rowStride - pixelStride * dstW

                val fullBmp = Bitmap.createBitmap(
                    dstW + rowPadding / pixelStride,
                    dstH,
                    Bitmap.Config.ARGB_8888
                )
                fullBmp.copyPixelsFromBuffer(buffer)
                val cropped = if (rowPadding > 0) {
                    Bitmap.createBitmap(fullBmp, 0, 0, dstW, dstH)
                } else {
                    fullBmp
                }

                val out = ByteArrayOutputStream()
                cropped.compress(Bitmap.CompressFormat.JPEG, captureQuality, out)
                val bytes = out.toByteArray()
                if (cropped !== fullBmp) cropped.recycle()
                fullBmp.recycle()

                runOnUiThread {
                    frameEventSink?.success(
                        mapOf(
                            "bytes" to bytes,
                            "width" to dstW,
                            "height" to dstH
                        )
                    )
                }
            } catch (_: Exception) {
            } finally {
                img.close()
            }
        }, captureHandler)
        return reader
    }

    private fun stopScreenCapture() {
        try {
            virtualDisplay?.release()
        } catch (_: Exception) {}
        virtualDisplay = null
        try {
            imageReader?.close()
        } catch (_: Exception) {}
        imageReader = null
        try {
            mediaProjection?.stop()
        } catch (_: Exception) {}
        mediaProjection = null
        try {
            captureThread?.quitSafely()
        } catch (_: Exception) {}
        captureThread = null
        captureHandler = null
        try {
            val stopIntent = Intent(this, ScreenCaptureService::class.java).apply {
                action = ScreenCaptureService.ACTION_STOP
            }
            startService(stopIntent)
        } catch (_: Exception) {}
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
        } catch (_: Exception) {}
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

    override fun onDestroy() {
        stopScreenCapture()
        super.onDestroy()
    }
}
