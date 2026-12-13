package com.bearricade.app.wallet

import android.util.Base64
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.security.MessageDigest
import org.json.JSONObject

/** Fixed SPL instructions generated at build time by tools/wallet/templates.js.
 * The network cannot supply instructions, signers, recipients or program IDs.
 * The associated token program enforces the owner's canonical token account. */
internal object Deed {
    private val program = "06ddf6e1ee758fde18425dbce46ccddab61afc4d83b90d27febdf928d8a18bfc"
        .chunked(2).map { it.toInt(16).toByte() }.toByteArray()

    fun build(layout: JSONObject, owner: ByteArray, id: String, plan: JSONObject): ByteArray {
        require(owner.size == 32 && plan.getString("parcel") == id)
        val mint = MessageDigest.getInstance("SHA-256").digest(owner + "bearicado-v1-$id".toByteArray() + program)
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
        set("account",Base64.decode(plan.getString("account"),Base64.NO_WRAP))
        set("block",Base64.decode(plan.getString("block"),Base64.NO_WRAP))
        set("rent",ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN).putLong(rent).array())
        return packet
    }
}
