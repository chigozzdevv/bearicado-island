package com.bearricade.app.wallet

import java.security.KeyPairGenerator
import java.security.Signature
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DeedTest {
    @Test
    fun verifiesOnlyTheSignedMessageAndIssuer() {
        val pair = KeyPairGenerator.getInstance("Ed25519").generateKeyPair()
        val key = pair.public.encoded.takeLast(32).toByteArray()
        val message = "East Bank".encodeToByteArray()
        val signature = Signature.getInstance("Ed25519").run {
            initSign(pair.private)
            update(message)
            sign()
        }
        val packet = ByteArray(129) + message
        val offset = 129
        assertTrue(Deed.validSignature(key, signature, packet, offset))
        assertFalse(Deed.validSignature(key, signature, packet, offset - 1))
        assertFalse(Deed.validSignature(key, signature.copyOf(63), packet, offset))
        assertFalse(Deed.validSignature(key.reversedArray(), signature, packet, offset))
        packet[offset]++
        assertFalse(Deed.validSignature(key, signature, packet, offset))
    }
}
