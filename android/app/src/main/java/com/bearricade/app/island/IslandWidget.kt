package com.bearricade.app.island

import android.app.PendingIntent
import android.net.Uri
import android.app.job.JobParameters
import android.app.job.JobService
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import com.bearricade.app.R
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import kotlinx.coroutines.*

class IslandWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, manager: AppWidgetManager, ids: IntArray) {
        Watch.schedule(c)
        render(c)
        val pending = goAsync()
        CoroutineScope(Dispatchers.IO).launch {
            try { withTimeoutOrNull(7800) { Watch.refresh(c) } } finally { pending.finish() }
        }
    }
    override fun onDisabled(c: Context) = Watch.schedule(c)

    companion object {
        fun render(c: Context) {
            val manager = AppWidgetManager.getInstance(c)
            val target = ComponentName(c, IslandWidget::class.java)
            if (manager.getAppWidgetIds(target).isEmpty()) return
            val house = Watch.prefs(c)
            val q = Watch.saved(c)?.takeIf(Watch::fresh)
            val area = house.getInt("area",0)
            val night = house.getInt("winter",1)
            val views = RemoteViews(c.packageName,R.layout.island)
            views.setTextViewText(R.id.site,"BEARICADO   /   " + if(area>0) "$area m²" else "Night $night")
            views.setTextViewText(R.id.danger,Watch.label(q))
            views.setTextViewText(R.id.price,if(q!=null) Watch.amount(q) else "SOL offline")
            views.setTextViewText(R.id.provider, if(q!=null) "CoinGecko" else "")
            views.setOnClickPendingIntent(R.id.island_tile,Watch.open(c,q))
            val attribution = Intent(Intent.ACTION_VIEW, Uri.parse("https://www.coingecko.com/en/coins/solana"))
            views.setOnClickPendingIntent(R.id.provider,PendingIntent.getActivity(c,22,attribution,PendingIntent.FLAG_IMMUTABLE))
            manager.updateAppWidget(target,views)
        }
    }
}

class TideJob : JobService() {
    private var task: Job? = null
    override fun onStartJob(params: JobParameters): Boolean {
        task = CoroutineScope(Dispatchers.Main).launch {
            try { Watch.refresh(this@TideJob) } finally { if(isActive) jobFinished(params,false) }
        }
        return true
    }
    override fun onStopJob(params: JobParameters): Boolean { task?.cancel();return false }
}

class WeatherPush : FirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        if (message.data["event"] == "weather" && Watch.enabled(this)) runBlocking { Watch.refresh(this@WeatherPush) }
    }
}
