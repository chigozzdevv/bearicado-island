package com.bearricade.app

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/** Keep the installed launcher component stable while the game owns its title screen. */
class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val game = Intent(this, GameActivity::class.java)
        if (BuildConfig.DEBUG) {
            game.putExtra(GameActivity.BENCHMARK_EXTRA, intent.getBooleanExtra(GameActivity.BENCHMARK_EXTRA, false))
            game.putExtra(GameActivity.TRACE_EXTRA, intent.getBooleanExtra(GameActivity.TRACE_EXTRA, false))
            game.putExtra(GameActivity.VULKAN_EXTRA, intent.getBooleanExtra(GameActivity.VULKAN_EXTRA, false))
            game.putExtra(GameActivity.ISOLATION_EXTRA, intent.getBooleanExtra(GameActivity.ISOLATION_EXTRA, false))
        }
        startActivity(game)
        finish()
    }
}
