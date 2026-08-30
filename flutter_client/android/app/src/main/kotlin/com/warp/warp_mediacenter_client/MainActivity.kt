package com.warp.warp_mediacenter_client

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import android.util.Log
import android.view.View
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var externalPlayerEvents: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        keepScreenOn()
        applyImmersiveMode()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        NativeMedia3PlayerPlugin.registerWith(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, EXTERNAL_PLAYER_METHODS)
            .setMethodCallHandler { call, result -> handleExternalPlayerCall(call, result) }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EXTERNAL_PLAYER_EVENTS)
            .setStreamHandler(
                object : EventChannel.StreamHandler {
                    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                        externalPlayerEvents = events
                    }

                    override fun onCancel(arguments: Any?) {
                        externalPlayerEvents = null
                    }
                },
            )
    }

    @Deprecated("Flutter owns remote Back through page/dialog shortcuts.")
    override fun onBackPressed() {
        // Consume Android's native Activity back so remote Back doesn't also
        // close the app after Flutter handles the key event.
    }

    override fun onResume() {
        super.onResume()
        keepScreenOn()
        applyImmersiveMode()
    }

    override fun onDestroy() {
        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        super.onDestroy()
    }

    @Deprecated("Uses startActivityForResult for external player result compatibility.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != EXTERNAL_PLAYER_REQUEST_CODE) return
        externalPlayerEvents?.success(
            mapOf(
                "type" to "result",
                "resultCode" to if (resultCode == Activity.RESULT_OK) "ok" else "canceled",
                "positionMs" to (readLongExtra(data, "position") ?: readLongExtra(data, "extra_position")),
                "durationMs" to (readLongExtra(data, "duration") ?: readLongExtra(data, "extra_duration")),
            ),
        )
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) applyImmersiveMode()
    }

    private fun applyImmersiveMode() {
        window.decorView.systemUiVisibility =
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY or
                View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE
    }

    private fun keepScreenOn() {
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun handleExternalPlayerCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "isMxPlayerInstalled" -> result.success(isPackageInstalled(MX_PLAYER_FREE_PACKAGE))
                "openMxPlayerInstallPage" -> result.success(openInstallPage(MX_PLAYER_FREE_PACKAGE))
                "launchMxPlayer" -> {
                    val url = call.argument<String>("url") ?: ""
                    if (url.isBlank()) {
                        result.error("MX_PLAYER_ARGUMENT_ERROR", "url is required", null)
                        return
                    }
                    val title = call.argument<String>("title")
                    val positionMs = call.argument<Number>("positionMs")?.toLong()
                    val subtitles = readExternalSubtitles(call.argument<List<Any?>>("subtitles"))
                    result.success(launchMxPlayer(url, title, positionMs, subtitles))
                }

                else -> result.notImplemented()
            }
        } catch (error: Throwable) {
            result.error("EXTERNAL_PLAYER_ERROR", error.message, null)
        }
    }

    private fun launchMxPlayer(
        url: String,
        title: String?,
        positionMs: Long?,
        subtitles: List<MxSubtitle>,
    ): Boolean {
        if (!isPackageInstalled(MX_PLAYER_FREE_PACKAGE)) return false
        Log.i(TAG, "launchMxPlayer positionMs=${positionMs ?: 0L} title=${!title.isNullOrBlank()} subtitles=${subtitles.size} url=$url")
        val uri = Uri.parse(url)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            // MX Player requires the concrete activity class for HTTP/HTTPS
            // streams to return Activity.onActivityResult().
            setClassName(MX_PLAYER_FREE_PACKAGE, MX_PLAYER_FREE_ACTIVITY)
            setDataAndType(uri, inferVideoMime(url))
            putExtra("return_result", true)
            title?.takeIf { it.isNotBlank() }?.let {
                putExtra("title", it)
            }
            uri.lastPathSegment?.takeIf { it.isNotBlank() }?.let { filename ->
                putExtra("filename", filename)
            }
            positionMs?.takeIf { it > 0L }?.let {
                val position = it.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()
                putExtra("position", position)
            }
            if (subtitles.isNotEmpty()) {
                val subtitleUris = subtitles.map { Uri.parse(it.url) }.toTypedArray()
                putExtra("subs", subtitleUris)
                putExtra("subs.name", subtitles.map { it.name }.toTypedArray())
                putExtra("subs.filename", subtitles.map { it.fileName }.toTypedArray())
                putExtra("subs.enable", arrayOf(subtitleUris.first()))
            }
        }
        startActivityForResult(intent, EXTERNAL_PLAYER_REQUEST_CODE)
        return true
    }

    private fun readExternalSubtitles(value: List<Any?>?): List<MxSubtitle> {
        if (value.isNullOrEmpty()) return emptyList()
        return value.mapNotNull { raw ->
            val map = raw as? Map<*, *> ?: return@mapNotNull null
            val url = map["url"]?.toString()?.takeIf { it.isNotBlank() } ?: return@mapNotNull null
            val fileName = map["fileName"]?.toString()?.takeIf { it.isNotBlank() }
                ?: Uri.parse(url).lastPathSegment
                ?: "subtitle.srt"
            val name = map["name"]?.toString()?.takeIf { it.isNotBlank() } ?: fileName
            MxSubtitle(url = url, name = name, fileName = fileName)
        }
    }

    private fun inferVideoMime(url: String): String {
        val path = Uri.parse(url).path.orEmpty().lowercase()
        return when {
            path.endsWith(".mkv") -> "video/x-matroska"
            path.endsWith(".mp4") || path.endsWith(".m4v") -> "video/mp4"
            path.endsWith(".mov") -> "video/quicktime"
            path.endsWith(".webm") -> "video/webm"
            path.endsWith(".avi") -> "video/x-msvideo"
            path.endsWith(".ts") || path.endsWith(".m2ts") -> "video/mp2t"
            else -> "video/*"
        }
    }

    private fun openInstallPage(packageName: String): Boolean {
        val marketIntent = Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=$packageName"))
        if (tryStartActivity(marketIntent)) return true
        return tryStartActivity(
            Intent(Intent.ACTION_VIEW, Uri.parse("https://play.google.com/store/apps/details?id=$packageName")),
        )
    }

    private fun tryStartActivity(intent: Intent): Boolean = try {
        startActivity(intent)
        true
    } catch (_: ActivityNotFoundException) {
        false
    }

    private fun isPackageInstalled(packageName: String): Boolean = try {
        packageManager.getPackageInfo(packageName, 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }

    private fun readLongExtra(intent: Intent?, key: String): Long? {
        if (intent?.hasExtra(key) != true) return null
        return when (val value = intent.extras?.get(key)) {
            is Number -> value.toLong()
            is String -> value.toLongOrNull()
            else -> null
        }
    }

    companion object {
        private const val EXTERNAL_PLAYER_METHODS = "warp/external_player/methods"
        private const val EXTERNAL_PLAYER_EVENTS = "warp/external_player/events"
        private const val MX_PLAYER_FREE_PACKAGE = "com.mxtech.videoplayer.ad"
        private const val MX_PLAYER_FREE_ACTIVITY = "com.mxtech.videoplayer.ad.ActivityScreen"
        private const val EXTERNAL_PLAYER_REQUEST_CODE = 8104
        private const val TAG = "WarpExternalPlayer"
    }
}

private data class MxSubtitle(
    val url: String,
    val name: String,
    val fileName: String,
)
