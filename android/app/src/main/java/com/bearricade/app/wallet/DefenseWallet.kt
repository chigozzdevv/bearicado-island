package com.bearricade.app.wallet

import android.net.Uri
import android.util.Base64
import com.bearricade.app.BuildConfig
import com.bearricade.app.RaidApi
import com.funkatronics.encoders.Base58
import com.solana.mobilewalletadapter.clientlib.ActivityResultSender
import com.solana.mobilewalletadapter.clientlib.ConnectionIdentity
import com.solana.mobilewalletadapter.clientlib.MobileWalletAdapter
import com.solana.mobilewalletadapter.clientlib.Solana
import com.solana.mobilewalletadapter.clientlib.TransactionResult
import org.json.JSONObject
import java.io.IOException

internal class DefenseWallet(private val sender: ActivityResultSender) {
    private val adapter by lazy {
        val configuredIdentity = BuildConfig.IDENTITY_URL.ifBlank { BuildConfig.BACKEND_URL }
        val uri = Uri.parse(configuredIdentity)
        require(uri.scheme == "https" && !uri.host.isNullOrBlank()) {
            "Live signing needs an HTTPS wallet identity."
        }
        MobileWalletAdapter(
            connectionIdentity = ConnectionIdentity(uri, Uri.parse("favicon.ico"), "Bearicado Island"),
        ).apply { blockchain = Solana.Mainnet }
    }

    private val deeds by lazy {
        val uri = Uri.parse(BuildConfig.IDENTITY_URL.ifBlank { BuildConfig.BACKEND_URL })
        require(uri.scheme == "https")
        MobileWalletAdapter(connectionIdentity = ConnectionIdentity(uri,Uri.parse("favicon.ico"),"Bearicado Island"))
            .apply { blockchain = Solana.Devnet }
    }

    suspend fun claim(layout: JSONObject, owner: String, parcel: String, plan: JSONObject) {
        require(plan.getString("owner") == owner)
        if (plan.optBoolean("existing")) return
        val result = deeds.transact(sender) { auth ->
            val key = auth.accounts.firstOrNull()?.publicKey ?: error("Choose your island wallet.")
            require(Base58.encodeToString(key)==owner) { "Choose the linked wallet." }
            val packet = Deed.build(layout,key,parcel,plan)
            signAndSendTransactions(arrayOf(packet)).signatures.firstOrNull() ?: error("No Devnet signature.")
        }
        when(result) {
            is TransactionResult.Success -> Unit
            is TransactionResult.NoWalletFound -> error("Choose a Devnet wallet.")
            is TransactionResult.Failure -> throw IOException(result.message,result.e)
        }
    }

    data class SignedMessage(val challengeId: String, val signature: String)

    suspend fun sign(challengeFor: suspend (String) -> JSONObject): SignedMessage {
        val result = adapter.transact(sender) { authorization ->
            val publicKey = authorization.accounts.firstOrNull()?.publicKey
                ?: throw IOException("The wallet did not provide an account.")
            val challenge = challengeFor(Base58.encodeToString(publicKey))
            val bytes = challenge.getString("message").encodeToByteArray()
            val response = signMessagesDetached(arrayOf(bytes), arrayOf(publicKey))
            val signature = response.messages.firstOrNull()?.signatures?.firstOrNull()
                ?.takeIf { it.size == 64 } ?: throw IOException("The wallet returned an invalid signature.")
            SignedMessage(challenge.getString("challengeId"), Base64.encodeToString(signature, Base64.NO_WRAP))
        }
        return when (result) {
            is TransactionResult.Success -> result.payload
            is TransactionResult.NoWalletFound -> throw IOException("Open an Android wallet that supports Solana Mobile Wallet Adapter.")
            is TransactionResult.Failure -> throw IOException(result.message, result.e)
        }
    }

    suspend fun seal(api: RaidApi, calloutId: String, plan: JSONObject): JSONObject {
        val signed = sign { api.challenge(calloutId, it, plan) }
        return api.confirm(signed.challengeId, signed.signature)
    }
}
