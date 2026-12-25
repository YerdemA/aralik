package com.yerdema.kabaca

import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.Settings
import java.io.File
import java.security.MessageDigest
import com.google.android.play.core.review.ReviewManagerFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Short sound effects (lib/data/sound.dart). Dart sends each Ogg once;
    // it is kept in the cache directory and loaded into a SoundPool.
    private var soundPool: SoundPool? = null
    private val soundIds = mutableMapOf<String, Int>()

    // Samples the pool has finished decoding, and plays asked for before
    // that (the intro sound is played right after it is sent).
    private val readyIds = mutableSetOf<Int>()
    private val pendingIds = mutableSetOf<Int>()

    // Invite links (lib/data/invite_links.dart): the one the app was
    // started with is asked for once; later ones are sent as they come.
    private var links: MethodChannel? = null
    private var initialLink: String? = null

    // Ads (Ads.kt, lib/data/ads.dart).
    private var ads: Ads? = null

    // The daily reminder (Reminders.kt, lib/data/reminders.dart).
    private var reminders: ReminderChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initialLink = linkOf(intent)
        ads?.dispose()
        ads = Ads(this, flutterEngine.dartExecutor.binaryMessenger)
        reminders = ReminderChannel(this, flutterEngine.dartExecutor.binaryMessenger)
        links = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yerdema.kabaca/links")
            .apply {
                setMethodCallHandler { call, result ->
                    if (call.method == "initial") {
                        result.success(initialLink)
                        initialLink = null
                    } else {
                        result.notImplemented()
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yerdema.kabaca/sound")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "load" -> {
                        val name = call.argument<String>("name")
                        val bytes = call.argument<ByteArray>("bytes")
                        result.success(name != null && bytes != null && loadSound(name, bytes))
                    }
                    "play" -> result.success(playSound(call.argument<String>("name") ?: ""))
                    else -> result.notImplemented()
                }
            }
        // Opens the app's Play Store page for the update notice
        // (lib/data/store_link.dart), and Play's own rating dialog
        // (lib/data/store_review.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yerdema.kabaca/store")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openStore" -> result.success(openStore())
                    "requestReview" -> {
                        requestReview()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // The leaderboard's device key (lib/data/device_key.dart): a hash of
        // the per-app device id, which survives reinstalling the app.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yerdema.kabaca/device")
            .setMethodCallHandler { call, result ->
                if (call.method == "deviceKey") {
                    result.success(deviceKey())
                } else {
                    result.notImplemented()
                }
            }
        // Saves a card to the gallery (lib/data/gallery.dart): Pictures/Kabaca,
        // through MediaStore, which needs no permission from Android 10 on.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yerdema.kabaca/gallery")
            .setMethodCallHandler { call, result ->
                if (call.method == "saveImage") {
                    val bytes = call.argument<ByteArray>("bytes")
                    val name = call.argument<String>("name")
                    result.success(bytes != null && name != null && saveImage(bytes, name))
                } else {
                    result.notImplemented()
                }
            }
        // Android's HTTP proxy for the current network (lib/data/net.dart):
        // dart:io does not read it by itself.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.yerdema.kabaca/net")
            .setMethodCallHandler { call, result ->
                if (call.method == "proxy") {
                    result.success(proxy())
                } else {
                    result.notImplemented()
                }
            }
    }

    /** False before Android 10 (it would need a storage permission). */
    private fun saveImage(bytes: ByteArray, name: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val resolver = contentResolver
        return try {
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, name)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Kabaca")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                ?: return false
            val written = resolver.openOutputStream(uri)?.use { it.write(bytes); true } ?: false
            if (!written) {
                resolver.delete(uri, null, null)
                return false
            }
            values.clear()
            values.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val link = linkOf(intent) ?: return
        links?.invokeMethod("open", link)
    }

    private fun linkOf(intent: Intent?): String? =
        if (intent?.action == Intent.ACTION_VIEW) intent.dataString else null

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        reminders?.onPermissionResult(requestCode)
    }

    override fun onPause() {
        Reminders.appInFront = false
        ads?.onPause()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        Reminders.appInFront = true
        ads?.onResume()
    }

    override fun onDestroy() {
        ads?.dispose()
        ads = null
        soundPool?.release()
        soundPool = null
        soundIds.clear()
        readyIds.clear()
        pendingIds.clear()
        super.onDestroy()
    }

    private fun pool(): SoundPool = soundPool ?: SoundPool.Builder()
        .setMaxStreams(4)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .build()
        .also { pool ->
            pool.setOnLoadCompleteListener { _, id, status ->
                if (status != 0) return@setOnLoadCompleteListener
                readyIds.add(id)
                if (pendingIds.remove(id)) startSound(id)
            }
            soundPool = pool
        }

    private fun loadSound(name: String, bytes: ByteArray): Boolean {
        if (soundIds.containsKey(name)) return true
        return try {
            val file = File(File(cacheDir, "sounds").apply { mkdirs() }, "$name.ogg")
            file.writeBytes(bytes)
            soundIds[name] = pool().load(file.path, 1)
            true
        } catch (_: Exception) {
            false
        }
    }

    /** Plays [name] unless the phone is on silent or vibrate. */
    private fun playSound(name: String): Boolean {
        val id = soundIds[name] ?: return false
        if (id !in readyIds) {
            pendingIds.add(id)
            return true
        }
        return startSound(id)
    }

    private fun startSound(id: Int): Boolean {
        val audio = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return false
        return pool().play(id, 0.7f, 0.7f, 1, 0, 1f) != 0
    }

    /** "host:port" of the proxy in use, or null (also for a PAC file Android cannot serve). */
    private fun proxy(): String? = try {
        val info = (getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager).defaultProxy
        val host = info?.host
        if (info == null || host.isNullOrEmpty() || info.port <= 0) null else "$host:${info.port}"
    } catch (_: Exception) {
        null
    }

    private fun deviceKey(): String? {
        val id = Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
        if (id.isNullOrEmpty()) return null
        val digest = MessageDigest.getInstance("SHA-256")
            .digest("kabaca-device:$id".toByteArray(Charsets.UTF_8))
        return digest.joinToString("") { "%02x".format(it) }
    }

    /** Play decides whether its dialog appears, and does not say. */
    private fun requestReview() {
        val manager = ReviewManagerFactory.create(this)
        manager.requestReviewFlow().addOnCompleteListener { task ->
            if (task.isSuccessful && !isFinishing) manager.launchReviewFlow(this, task.result)
        }
    }

    private fun openStore(): Boolean {
        val pages = listOf(
            "market://details?id=$packageName",
            "https://play.google.com/store/apps/details?id=$packageName",
        )
        for (page in pages) {
            try {
                startActivity(
                    Intent(Intent.ACTION_VIEW, Uri.parse(page))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                return true
            } catch (_: ActivityNotFoundException) {
                // try the next one
            }
        }
        return false
    }
}
