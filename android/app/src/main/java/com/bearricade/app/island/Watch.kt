package com.bearricade.app.island

import android.Manifest
import android.app.*
import android.app.job.JobInfo
import android.app.job.JobScheduler
import android.appwidget.AppWidgetManager
import android.content.*
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import com.bearricade.app.GameActivity
import com.bearricade.app.R
import com.bearricade.app.RaidApi
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import org.json.JSONObject
import java.util.Locale

internal object Watch {
    private const val CHANNEL = "river"
    private const val TOPIC = "island-weather"
    private const val JOB = 1727
    private const val ALERT = 260
    const val OPEN = "com.bearricade.app.WATCH"
    private const val ASK = 804
    fun prefs(c: Context) = c.getSharedPreferences("island", Context.MODE_PRIVATE)
    fun allowed(c: Context) = (Build.VERSION.SDK_INT < 33 ||
        c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
        c.getSystemService(NotificationManager::class.java).areNotificationsEnabled()
    fun enabled(c: Context) = prefs(c).getBoolean("notify",false) && allowed(c)
    fun toggle(host: Activity) {
        if (!enabled(host) && !allowed(host)) {
            if (Build.VERSION.SDK_INT >= 33) host.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK)
            else host.startActivity(Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(android.provider.Settings.EXTRA_APP_PACKAGE,host.packageName))
        } else set(host,!enabled(host))
    }
    fun permission(host: Activity, code: Int) {
        if (code == ASK) set(host,allowed(host))
    }
    private fun set(c: Context, value: Boolean) {
        prefs(c).edit().putBoolean("notify",value).apply()
        if (!value) {
            c.getSystemService(NotificationManager::class.java).cancel(ALERT)
            prefs(c).edit().remove("alerted").apply()
        }
        schedule(c)
        if (FirebaseApp.getApps(c).isNotEmpty()) {
            val fcm = FirebaseMessaging.getInstance()
            fcm.isAutoInitEnabled = value
            if (value) fcm.subscribeToTopic(TOPIC) else fcm.unsubscribeFromTopic(TOPIC)
        }
    }
    fun schedule(c: Context) {
        val scheduler = c.getSystemService(JobScheduler::class.java)
        val widgets = AppWidgetManager.getInstance(c).getAppWidgetIds(ComponentName(c, IslandWidget::class.java))
        if (widgets.isEmpty() && !enabled(c)) scheduler.cancel(JOB)
        else if (scheduler.getPendingJob(JOB) == null) scheduler.schedule(
            JobInfo.Builder(JOB, ComponentName(c, TideJob::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY).setPeriodic(900_000L).setPersisted(true).build())
    }
    fun open(c: Context, quote: JSONObject?): PendingIntent {
        val deep = quote?.optString("kind") in listOf("storm","red","thaw")
        val action = Intent(c, GameActivity::class.java)
            .setAction(if (deep) OPEN else Intent.ACTION_MAIN)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        if (deep) action.putExtra("marketStamp",quote!!.getLong("at")).putExtra("destination",quote.getString("kind"))
        return PendingIntent.getActivity(c,if(deep) 21 else 20,action,PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
    fun saved(c: Context): JSONObject? = prefs(c).getString("market",null)?.let { JSONObject(it) }
    fun fresh(q: JSONObject?): Boolean = q != null && System.currentTimeMillis()/1000-q.optLong("at") in -60L..900L
    fun amount(q: JSONObject) = String.format(Locale.US,"SOL $%.2f",q.getDouble("price"))
    fun label(q: JSONObject?) = when (q?.optString("kind")) {
        "red" -> "River under attack"
        "storm" -> "Both gates at risk"
        "frost" -> "Ice forming"
        "thaw" -> "Expedition open"
        "calm" -> "Village quiet"
        else -> "Village"
    }
    suspend fun refresh(c: Context): JSONObject? {
        val latest = runCatching { RaidApi().market() }.getOrNull()
        return update(c.applicationContext, latest)
    }
    @Synchronized fun update(c: Context, latest: JSONObject?): JSONObject? {
        var snapshot = saved(c)
        if (latest != null && fresh(latest) && latest.optLong("at") >= (snapshot?.optLong("at") ?: 0L)) {
            snapshot = latest
            prefs(c).edit().putString("market",latest.toString()).apply()
        }
        IslandWidget.render(c)
        val nm = c.getSystemService(NotificationManager::class.java)
        if (!enabled(c)) return snapshot
        val current = snapshot?.takeIf(::fresh) ?: run { nm.cancel(ALERT); return snapshot }
        val kind = current.optString("kind")
        val last = prefs(c).getString("alerted","")
        if (last == kind) return snapshot
        prefs(c).edit().putString("alerted",kind).apply()
        if (kind !in listOf("red","storm","thaw")) { nm.cancel(ALERT); return snapshot }
        if (last == "storm" && kind == "red") { nm.cancel(ALERT); return snapshot }
        nm.createNotificationChannel(NotificationChannel(CHANNEL, "Island alerts", NotificationManager.IMPORTANCE_DEFAULT))
        val note = Notification.Builder(c,CHANNEL).setSmallIcon(R.drawable.snow_peak)
            .setContentTitle(label(current)).setContentText(amount(current)+"  ·  CoinGecko")
            .setContentIntent(open(c,current)).setAutoCancel(true).setOnlyAlertOnce(last=="storm" && kind=="red")
            .setTimeoutAfter((current.getLong("at")+900)*1000L-System.currentTimeMillis())
            .setColor(Color.rgb(244,184,103)).build()
        if (allowed(c)) nm.notify(ALERT,note)
        return snapshot
    }
}
