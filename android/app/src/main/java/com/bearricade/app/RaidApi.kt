package com.bearricade.app

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URI
import java.net.UnknownHostException

internal class RaidApi(private val baseUrl: String = BuildConfig.BACKEND_URL) {
    suspend fun callout(): JSONObject = request("/callouts/current")

    suspend fun challenge(calloutId: String, playerId: String, plan: JSONObject): JSONObject =
        request("/seals/request", JSONObject().put("calloutId", calloutId).put("playerId", playerId).put("plan", plan))

    suspend fun confirm(challengeId: String, signature: String): JSONObject =
        request("/seals/confirm", JSONObject().put("challengeId", challengeId).put("signature", signature))

    suspend fun night(): JSONObject = request("/nights/current")

    suspend fun nightChallenge(action: String, playerId: String, input: JSONObject): JSONObject =
        request("/nights/$action/request", JSONObject()
            .put("calloutId", input.getString("date")).put("playerId", playerId).put("plan", input.optJSONObject("plan"))
            .put("territoryId", input.optString("territoryId")).put("expeditionId", input.optString("expeditionId"))
            .put("kills", input.optInt("kills")).put("partner", input.optString("partner"))
            .put("receipt", input.optString("receipt")))

    suspend fun standings(owner: String): JSONObject =
        request("/territories/standings" + if (owner.isBlank()) "" else "?wallet=$owner")

    suspend fun expedition(owner: String, permit: String, date: String, territoryId: String): JSONObject =
        request("/territories/expeditions", JSONObject().put("playerId", owner)
            .put("orderPermit", permit).put("date", date).put("territoryId", territoryId))

    suspend fun nightConfirm(action: String, challengeId: String, signature: String): JSONObject =
        request("/nights/$action/confirm", JSONObject().put("challengeId", challengeId).put("signature", signature))

    suspend fun market(): JSONObject = request("/island/current")
    suspend fun deedPlan(parcel: String, session: String) =
        request("/island/plan",JSONObject().put("parcel",parcel).put("session",session))

    suspend fun walletRequest(owner: String, parcel: String): JSONObject =
        walletPost("/island/request",JSONObject().put("playerId",owner).put("parcel",parcel))
    suspend fun walletReceipt(challenge: String, signature: String): JSONObject =
        walletPost("/island/confirm",JSONObject().put("challengeId",challenge).put("signature",signature))

    private suspend fun walletPost(path: String, body: JSONObject): JSONObject {
        // Network resolution can briefly fail while Android switches apps.
        repeat(2) { attempt ->
            try {
                return request(path, body)
            } catch (_: UnknownHostException) {
                delay(600L * (attempt + 1))
            }
        }
        return request(path, body)
    }

    private suspend fun request(path: String, body: JSONObject? = null): JSONObject = withContext(Dispatchers.IO) {
        if (baseUrl.isBlank()) throw IOException("Daily service is unavailable. Practice is ready.")
        val base = URI(baseUrl)
        val isLocal = BuildConfig.DEBUG && base.scheme == "http" && base.host in setOf("10.0.2.2", "127.0.0.1", "localhost")
        require((base.scheme == "https" || isLocal) && base.host != null && base.userInfo == null && base.query == null && base.fragment == null) {
            "The live service URL must use HTTPS. Debug builds can use the local emulator host."
        }
        val connection = URI(baseUrl + path).toURL().openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 4500
            connection.readTimeout = 13000
            connection.instanceFollowRedirects = false
            connection.setRequestProperty("Accept", "application/json")
            if (body != null) {
                connection.requestMethod = "POST"
                connection.doOutput = true
                connection.setRequestProperty("Content-Type", "application/json; charset=utf-8")
                connection.outputStream.use { it.write(body.toString().encodeToByteArray()) }
            }
            val status = connection.responseCode
            if (status !in 200..299) {
                val problem = connection.errorStream?.bufferedReader()?.use { it.readText() }
                val message = problem?.let { runCatching { JSONObject(it).optString("error") }.getOrNull() }
                throw IOException(message?.takeIf(String::isNotBlank) ?: "Live service returned $status.")
            }
            JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
        } finally {
            connection.disconnect()
        }
    }
}
