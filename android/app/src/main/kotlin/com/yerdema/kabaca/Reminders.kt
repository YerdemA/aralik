package com.yerdema.kabaca

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.text.ParseException
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * The daily reminder. Dart (lib/data/reminders.dart) sends the plan of the
 * coming days; it is kept here, and one alarm is set for the next entry.
 * Until Android 11 the alarm is exact. From Android 12 on that would need
 * a permission meant for alarm clocks, so it may come up to an hour late.
 */
object Reminders {
    /** MainActivity is on screen: no reminder over the game. */
    var appInFront = false

    private const val PREFS = "reminders"
    private const val PLAN = "plan"
    private const val CHANNEL = "daily"
    private const val NOTIFICATION_ID = 1

    private class Entry(val at: Long, val json: JSONObject)

    /** Replaces the plan and takes away a reminder still showing. */
    fun schedule(context: Context, items: List<Map<String, String>>) {
        save(context, items.map { JSONObject(it) })
        manager(context).cancel(NOTIFICATION_ID)
        setAlarm(context, load(context))
    }

    /**
     * The alarm went off, or the phone restarted or changed its clock:
     * shows an entry of today whose time has come, forgets the past ones
     * and sets the alarm for the next.
     */
    fun wake(context: Context) {
        val now = System.currentTimeMillis()
        val (due, coming) = load(context).partition { it.at <= now }
        save(context, coming.map { it.json })
        val last = due.lastOrNull()
        if (last != null && !appInFront && day(last.at) == day(now)) show(context, last.json)
        setAlarm(context, coming)
    }

    fun allowed(context: Context): Boolean {
        val manager = manager(context)
        if (!manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return true
        // Null until the first reminder is planned or shown.
        val channel = manager.getNotificationChannel(CHANNEL) ?: return true
        return channel.importance != NotificationManager.IMPORTANCE_NONE
    }

    private fun show(context: Context, entry: JSONObject) {
        val manager = manager(context)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    "Günün soruları hatırlatması",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ),
            )
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return
        val body = entry.optString("body")
        manager.notify(
            NOTIFICATION_ID,
            builder
                .setSmallIcon(R.drawable.ic_stat_reminder)
                .setColor(context.getColor(R.color.splash_navy))
                .setContentTitle(entry.optString("title"))
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setContentIntent(
                    PendingIntent.getActivity(
                        context,
                        0,
                        open,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                    ),
                )
                .setAutoCancel(true)
                .build(),
        )
    }

    private fun setAlarm(context: Context, plan: List<Entry>) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val wake = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, ReminderReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val next = plan.firstOrNull()
        if (next == null) {
            alarms.cancel(wake)
        } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            // An inexact alarm may be held back for three quarters of the
            // time left here: a day ahead, that is past midnight.
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.at, wake)
        } else {
            // Held back for an hour at most since Android 12.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.at, wake)
        }
    }

    /** The kept plan in order, its times read in the phone's zone now. */
    private fun load(context: Context): List<Entry> {
        val text = prefs(context).getString(PLAN, null) ?: return emptyList()
        val format = SimpleDateFormat("yyyy-MM-dd'T'HH:mm", Locale.US)
        return try {
            val array = JSONArray(text)
            (0 until array.length()).mapNotNull { i ->
                val json = array.getJSONObject(i)
                format.parse(json.getString("at"))?.let { Entry(it.time, json) }
            }.sortedBy { it.at }
        } catch (_: JSONException) {
            emptyList()
        } catch (_: ParseException) {
            emptyList()
        }
    }

    private fun save(context: Context, plan: List<JSONObject>) {
        prefs(context).edit().putString(PLAN, JSONArray(plan).toString()).apply()
    }

    private fun day(at: Long): String = SimpleDateFormat("yyyyMMdd", Locale.US).format(Date(at))

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun manager(context: Context) =
        context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Reminders.wake(context)
}

/** The Dart side's channel, and the permission question (Android 13+). */
class ReminderChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private var asking: MethodChannel.Result? = null
    private var couldExplain = false

    init {
        MethodChannel(messenger, "com.yerdema.kabaca/reminders").setMethodCallHandler { call, result ->
            when (call.method) {
                "allowed" -> result.success(Reminders.allowed(activity))
                "request" -> request(result)
                "schedule" -> {
                    Reminders.schedule(activity, call.arguments() ?: emptyList())
                    result.success(null)
                }
                "openSettings" -> {
                    openSettings()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /** "granted", "denied" (just now) or "blocked" (Android asks no more). */
    private fun request(result: MethodChannel.Result) {
        if (Reminders.allowed(activity)) return result.success("granted")
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU || asking != null || hasPermission()) {
            return result.success("blocked")
        }
        asking = result
        couldExplain = canExplain()
        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
    }

    fun onPermissionResult(code: Int) {
        if (code != REQUEST) return
        val answer = when {
            Reminders.allowed(activity) -> "granted"
            // Neither before nor after may the app explain: no question
            // was shown.
            !couldExplain && !canExplain() -> "blocked"
            else -> "denied"
        }
        asking?.success(answer)
        asking = null
    }

    private fun hasPermission() =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED

    private fun canExplain() =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            activity.shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS)

    private fun openSettings() {
        val page = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                .setData(Uri.fromParts("package", activity.packageName, null))
        }
        try {
            activity.startActivity(page)
        } catch (_: Exception) {
            // No such page on this phone.
        }
    }

    private companion object {
        const val REQUEST = 4201
    }
}
