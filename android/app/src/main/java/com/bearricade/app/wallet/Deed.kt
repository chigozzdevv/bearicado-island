package com.bearricade.app.wallet

import android.util.Base64
import com.funkatronics.encoders.Base58
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.security.MessageDigest
import org.bouncycastle.math.ec.rfc8032.Ed25519
import org.json.JSONObject

/** Fixed SPL instructions generated at build time by tools/wallet/templates.js.
 * The network cannot supply instructions, signers, recipients or program IDs.
 * The associated token program enforces the owner's canonical token account. */
internal object Deed {
    private const val MESSAGE = 129
    private fun hex(value: String) = value.chunked(2).map { it.toInt(16).toByte() }.toByteArray()
    private val program = hex("06ddf6e1ee758fde18425dbce46ccddab61afc4d83b90d27febdf928d8a18bfc")
    private val issuer = hex("483062e35010ea4f577cbb19f6b9aad20a89271ab0243c19b398fc3b6d80252d")

    private fun verifyIssuer(packet: ByteArray, signature: ByteArray) {
        require(signature.size == 64 && signature.any { it != 0.toByte() })
        require(packet[0].toInt() == 2 && packet[MESSAGE].toInt() == 2)
        // The header and compact account count take four bytes, followed by the payer.
        require(issuer.contentEquals(packet.copyOfRange(MESSAGE + 36, MESSAGE + 68)))
        require(validSignature(issuer, signature, packet, MESSAGE)) {
            "Invalid island signature. Reopen this claim."
        }
    }

    // The issuer is a raw Solana public key, independent of Android Keystore.
    internal fun validSignature(key: ByteArray, signature: ByteArray, packet: ByteArray, offset: Int): Boolean =
        key.size == Ed25519.PUBLIC_KEY_SIZE && signature.size == Ed25519.SIGNATURE_SIZE &&
            offset in packet.indices && Ed25519.verify(signature, 0, key, 0, packet, offset, packet.size - offset)

    fun build(layout: JSONObject, owner: ByteArray, id: String, plan: JSONObject): ByteArray {
        require(owner.size == 32 && plan.getString("parcel") == id)
        require(plan.getString("owner") == Base58.encodeToString(owner))
        require(layout.getString("issuer") == Base58.encodeToString(issuer))
        val hash = MessageDigest.getInstance("SHA-256")
        val seed = hash.digest("bearicado-v2-$id:".toByteArray() + owner)
            .take(16).joinToString("") { "%02x".format(it) }.toByteArray(Charsets.US_ASCII)
        val mint = hash.digest(issuer + seed + program)
        val rent = plan.getLong("rent")
        require(rent in 1L..10_000_000L) { "Unexpected Devnet rent. Retry later." }
        val packet = Base64.decode(layout.getString("wire"), Base64.NO_WRAP)
        fun set(field: String, value: ByteArray) {
            require(value.size == if (field=="rent") 8 else 32)
            val positions = layout.getJSONObject("offsets").getJSONArray(field)
            for (i in 0 until positions.length()) value.copyInto(packet, positions.getInt(i))
        }
        set("owner",owner)
        set("mint",mint)
        set("seed",seed)
        set("account",Base64.decode(plan.getString("account"),Base64.NO_WRAP))
        set("block",Base64.decode(plan.getString("block"),Base64.NO_WRAP))
        set("rent",ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN).putLong(rent).array())
        val signature = Base64.decode(plan.getString("signature"),Base64.NO_WRAP)
        verifyIssuer(packet,signature)
        signature.copyInto(packet,65)
        return packet
    }
}
