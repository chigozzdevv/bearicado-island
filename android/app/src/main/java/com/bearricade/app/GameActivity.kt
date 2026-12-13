package com.bearricade.app

import android.graphics.Color
import android.content.Intent
import com.bearricade.app.island.Watch
import android.os.Bundle
import android.view.KeyEvent
import android.view.ViewGroup
import android.widget.FrameLayout
import android.widget.Toast
import androidx.activity.addCallback
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import androidx.fragment.app.FragmentActivity
import com.bearricade.app.wallet.DefenseWallet
import com.solana.mobilewalletadapter.clientlib.ActivityResultSender
import org.godotengine.godot.Godot
import org.godotengine.godot.GodotFragment
import org.godotengine.godot.GodotHost
import org.godotengine.godot.plugin.GodotPlugin
import java.io.IOException

class GameActivity : FragmentActivity(), GodotHost {
    companion object {
        internal const val BENCHMARK_EXTRA = "bearicadoBenchmark"
        internal const val TRACE_EXTRA = "bearicadoTrace"
        internal const val VULKAN_EXTRA = "bearicadoVulkan"
        internal const val ISOLATION_EXTRA = "bearicadoIsolation"
    }

    private var fragment: GodotFragment? = null
    internal lateinit var wallet: DefenseWallet
        private set

    @Volatile internal var arrival: Long = 0
    @Volatile internal var destination: String = ""
    private fun receive(intent: Intent) {
        if (intent.action == Watch.OPEN) {
            destination = intent.getStringExtra("destination").orEmpty()
            arrival = intent.getLongExtra("marketStamp",0)
            intent.removeExtra("marketStamp")
        }
    }
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        receive(intent)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode,permissions,grantResults)
        Watch.permission(this,requestCode)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        receive(intent)
        Watch.schedule(this)
        wallet = DefenseWallet(ActivityResultSender(this))
        try {
            assets.open("project.binary").close()
        } catch (failure: IOException) {
            Toast.makeText(this, "Bearicado Island could not open its game files.", Toast.LENGTH_LONG).show()
            finish()
            return
        }
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val container = FrameLayout(this).apply {
            id = R.id.game_container
            setBackgroundColor(Color.rgb(17, 27, 35))
            layoutParams = FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        }
        setContentView(container)
        fragment = supportFragmentManager.findFragmentById(R.id.game_container) as? GodotFragment
        if (fragment == null) {
            fragment = GodotFragment().also {
                supportFragmentManager.beginTransaction().replace(R.id.game_container, it).commitNow()
            }
        }
        onBackPressedDispatcher.addCallback(this) { fragment?.onBackPressed() }
        hideSystemBars()
    }

    // Send a hardware Back through the same path as a gesture. Otherwise
    // the render view also receives it as Escape and navigates twice.
    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode != KeyEvent.KEYCODE_BACK) return super.dispatchKeyEvent(event)
        if (event.action == KeyEvent.ACTION_UP && !event.isCanceled) {
            onBackPressedDispatcher.onBackPressed()
        }
        return true
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideSystemBars()
    }

    override fun getActivity() = this
    override fun getGodot(): Godot? = fragment?.godot
    override fun getHostPlugins(engine: Godot): Set<GodotPlugin> = setOf(GameBridge(engine, this))
    override fun getCommandLine(): List<String> {
        if (!BuildConfig.DEBUG) return emptyList()
        val benchmark = intent.getBooleanExtra(BENCHMARK_EXTRA, false)
        val result = mutableListOf<String>()
        if (intent.getBooleanExtra(VULKAN_EXTRA, false)) {
            result.addAll(listOf("--rendering-method", "mobile", "--rendering-driver", "vulkan"))
        }
        if (benchmark || intent.getBooleanExtra(TRACE_EXTRA, false)) {
            result.add("--")
            result.add(if (benchmark) "--night-benchmark" else "--night-trace")
            if (benchmark && intent.getBooleanExtra(ISOLATION_EXTRA, false)) {
                result.add("--night-isolation")
            }
        }
        return result
    }

    private fun hideSystemBars() {
        WindowCompat.getInsetsController(window, window.decorView).apply {
            systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            hide(WindowInsetsCompat.Type.systemBars())
        }
    }

}
