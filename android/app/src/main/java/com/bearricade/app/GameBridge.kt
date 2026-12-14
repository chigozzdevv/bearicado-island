package com.bearricade.app

import android.content.Context
import com.bearricade.app.island.Watch
import com.bearricade.app.island.IslandWidget
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import com.bearricade.app.wallet.DefenseWallet
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONObject

internal class GameBridge(engine: Godot, private val host: GameActivity) : GodotPlugin(engine) {
    private val api = RaidApi()
    private val orders = host.getSharedPreferences("defense", Context.MODE_PRIVATE)
    private var signing = false

    override fun getPluginName() = "Bearricade"
    override fun getPluginSignals(): Set<SignalInfo> = setOf(
        SignalInfo("island_weather", String::class.java),
        SignalInfo("island_signed", String::class.java),
        SignalInfo("callout_updated", String::class.java),
        SignalInfo("defense_sealed", String::class.java),
        SignalInfo("night_updated", String::class.java),
        SignalInfo("night_signed", String::class.java),
        SignalInfo("territories_updated", String::class.java),
        SignalInfo("expedition_opened", String::class.java),
    )

    private var refreshing = false

    @UsedByGodot
    fun backgroundGame() {
        host.runOnUiThread { host.moveTaskToBack(true) }
    }

    @UsedByGodot
    fun islandOrigin(): String = BuildConfig.BACKEND_URL

    @UsedByGodot
    fun streamPrice(raw: String) {
        val quote = runCatching { JSONObject(raw) }.getOrNull() ?: return
        if (quote.optString("source") != "CoinGecko" || !Watch.fresh(quote)) return
        host.runOnUiThread { Watch.update(host.applicationContext, quote) }
    }

    @UsedByGodot
    fun watchStatus(): Boolean = Watch.enabled(host)

    @UsedByGodot
    fun toggleAlerts() = host.runOnUiThread { Watch.toggle(host) }

    @UsedByGodot
    fun islandArrival(): Boolean = host.arrival > 0L

    @UsedByGodot
    fun islandVisit(area: Int, night: Int) {
        host.runOnUiThread {
            Watch.prefs(host).edit().putInt("area",area).putInt("winter",night).apply()
            IslandWidget.render(host)
        }
    }

    @UsedByGodot
    fun refreshIsland() = onHost("island_weather") {
        if (refreshing) return@onHost JSONObject()
        refreshing = true
        try {
            val stamp = host.arrival
            val kind = host.destination
            host.arrival = 0
            val data = Watch.refresh(host)
            val response = JSONObject().put("arrival",stamp).put("destination",kind)
            if (data != null) response.put("quote",data)
            response
        } finally { refreshing = false }
    }

    @UsedByGodot
    fun submitDeed(parcel: String, owner: String, session: String) = onHost("island_signed") {
        check(!signing) { "Wallet busy." }
        signing = true
        try {
            val layout = host.assets.open("world/deeds.json").bufferedReader().use {
                JSONObject(it.readText()).getJSONObject(parcel)
            }
            val plan = api.deedPlan(parcel,session)
            host.wallet.claim(layout,owner,parcel,plan)
            JSONObject().put("submitted",parcel)
        } finally { signing = false }
    }

    @UsedByGodot
    fun signIsland(parcel: String, expected: String) = onHost("island_signed") {
        check(!signing) { "Wallet busy." }
        signing = true
        try {
            var owner = ""
            val signed = host.wallet.sign { key ->
                require(expected.isBlank() || key == expected) { "Use the same wallet as East Bank." }
                owner = key
                api.walletRequest(key,parcel)
            }
            host.lifecycle.currentStateFlow.first { it.isAtLeast(Lifecycle.State.RESUMED) }
            val record = api.walletReceipt(signed.challengeId,signed.signature)
            require(owner == record.getString("playerId")) { "Wallet mismatch." }
            record.put("success",true).put("requested",parcel)
        } finally { signing = false }
    }

    @UsedByGodot
    fun refreshCallout() = onHost("callout_updated") {
        api.callout().apply {
            optJSONObject("callout")?.let { callout ->
                val id = callout.getString("id")
                val accepted = orders.getString(id, null)
                if (accepted != null) {
                    put("seal", JSONObject().put("calloutId", id).put("plan", JSONObject(accepted)))
                }
            }
        }
    }

    @UsedByGodot
    fun sealDefense(planJson: String) = onHost("defense_sealed") {
        check(!signing) { "Finish the current wallet request first." }
        signing = true
        try {
            val requested = JSONObject(planJson)
            val accepted = host.wallet.seal(api, requested.getString("calloutId"), requested.getJSONObject("plan"))
                .getJSONObject("seal")
            val calloutId = accepted.getString("calloutId")
            val plan = accepted.getJSONObject("plan")
            orders.edit().putString(calloutId, plan.toString()).apply()
            JSONObject().put("success", true).put("calloutId", calloutId).put("plan", plan)
        } finally {
            signing = false
        }
    }

    @UsedByGodot
    fun refreshNight() = onHost("night_updated") {
        api.night().apply {
            optJSONObject("night")?.let { night ->
                val date = night.getString("date")
                put("locked", orders.contains("orders:$date"))
            }
        }
    }

    @UsedByGodot
    fun refreshTerritories(owner: String) = onHost("territories_updated") {
        api.standings(owner).put("owner", owner)
    }

    @UsedByGodot
    fun startExpedition(input: String) = onHost("expedition_opened") {
        val requested = JSONObject(input)
        val date = requested.getString("date")
        val territory = requested.getString("territoryId")
        val order = orders.getString("orders:$date", null)?.let(::JSONObject)
            ?: error("Lock in today’s crew before starting an expedition.")
        val permit = order.optString("orderPermit")
        require(permit.isNotBlank()) { "A new signed daily order is needed for expeditions." }
        api.expedition(order.getString("playerId"), permit, date, territory)
            .put("territoryId", territory).put("date", date).put("success", true)
    }

    @UsedByGodot
    fun signNight(input: String) = onHost("night_signed") {
        check(!signing) { "Finish the current wallet request first." }
        signing = true
        try {
            val requested = JSONObject(input)
            val action = requested.getString("action")
            require(action in setOf("orders", "claims", "rewards"))
            val date = requested.getString("date")
            val parcel = if (action == "rewards") requested.getString("partner") else requested.optString("territoryId")
            val key = "$action:$date:$parcel".trimEnd(':')
            val previousOwner = if (action == "claims") {
                orders.getString("orders:$date", null)?.let { JSONObject(it).getString("playerId") }
            } else null
            require(action != "orders" || !orders.contains(key)) { "Today’s defense has already started." }
            val binding = when (action) {
                "claims" -> requested.getString("expeditionId")
                "rewards" -> requested.getString("receipt")
                else -> "crew"
            }
            val pendingKey = "pending:$key:$binding:" + requested.optString("owner")
            val pending = orders.getString(pendingKey, null)?.let(::JSONObject)
            val signed = if (pending != null && System.currentTimeMillis() < pending.getLong("retryUntil")) {
                DefenseWallet.SignedMessage(pending.getString("challengeId"), pending.getString("signature"))
            } else {
                host.wallet.sign {
                    if (action == "rewards") require(requested.optString("owner") == it) { "Choose the linked wallet." }
                    require(previousOwner == null || previousOwner == it) { "Use the wallet that signed this Watch." }
                    api.nightChallenge(action, it, requested)
                }.also { message ->
                    orders.edit().putString(pendingKey, JSONObject()
                        .put("challengeId", message.challengeId).put("signature", message.signature)
                        .put("retryUntil", System.currentTimeMillis() + 45_000).toString()).commit()
                }
            }
            val accepted = api.nightConfirm(action, signed.challengeId, signed.signature).getJSONObject("seal")
            orders.edit().remove(pendingKey).putString(key, accepted.toString()).commit()
            JSONObject().put("success", true).put("action", action).put("date", date).put("seal", accepted)
        } finally {
            signing = false
        }
    }

    private fun onHost(signal: String, block: suspend () -> JSONObject) {
        host.runOnUiThread {
            host.lifecycleScope.launch {
                val payload = try {
                    block()
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (failure: Exception) {
                    JSONObject().put("success", false).put("error", failure.message ?: "Live service is unavailable.")
                }
                emitSignal(signal, payload.toString())
            }
        }
    }
}
