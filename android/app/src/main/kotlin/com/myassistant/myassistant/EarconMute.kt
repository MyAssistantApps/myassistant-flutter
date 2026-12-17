package com.myassistant.myassistant

import android.content.Context
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.util.Log

/**
 * NO "TODUK / TINII" ON THE ORB (owner, 2026-12-17).
 *
 * The phone's speech recogniser (Google's, in com.google.android.as) plays
 * its own start and stop tones every time listening opens or closes, on the
 * notification stream (USAGE_NOTIFICATION_EVENT). Android has no switch to
 * turn them off, so the notification stream is muted while the recogniser
 * runs and given back right after.
 *
 * Safety:
 * - Never touches a stream the user had already muted (it is not ours).
 * - Always unmutes: on release, on a 90 s safety timer, and on the next
 *   app start if the process died while muted (a saved flag).
 * - Any failure (some phones refuse) is swallowed: the tones play, nothing
 *   else breaks.
 */
object EarconMute {
    private const val STREAM = AudioManager.STREAM_NOTIFICATION
    private const val PREFS = "earcon_mute"
    private const val KEY = "muted_by_us"
    private const val SAFETY_MS = 90_000L

    private val main = Handler(Looper.getMainLooper())
    private var mutedByUs = false
    private var unmute: Runnable? = null

    private fun am(ctx: Context) = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    /** Mute now (if not already ours), and keep it until [release]. */
    fun hold(ctx: Context) {
        val c = ctx.applicationContext
        cancelPending()
        if (!mutedByUs) {
            try {
                val a = am(c)
                if (a.isStreamMute(STREAM)) return // the user's own mute: leave it
                a.adjustStreamVolume(STREAM, AudioManager.ADJUST_MUTE, 0)
                mutedByUs = true
                c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(KEY, true).apply()
            } catch (t: Throwable) {
                Log.w("hari/earcon", "mute refused: ${t.javaClass.simpleName}")
                return
            }
        }
        schedule(c, SAFETY_MS)
    }

    /** Unmute after [delayMs] (long enough for the closing tone to be skipped). */
    fun release(ctx: Context, delayMs: Long) {
        if (!mutedByUs) return
        cancelPending()
        schedule(ctx.applicationContext, delayMs.coerceIn(0L, 5_000L))
    }

    /** At app start: undo a mute a dead process left behind. */
    fun restoreIfLeft(ctx: Context) {
        val c = ctx.applicationContext
        val p = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        if (!p.getBoolean(KEY, false)) return
        try { am(c).adjustStreamVolume(STREAM, AudioManager.ADJUST_UNMUTE, 0) } catch (_: Throwable) {}
        p.edit().putBoolean(KEY, false).apply()
    }

    private fun schedule(c: Context, ms: Long) {
        val r = Runnable { doUnmute(c) }
        unmute = r
        main.postDelayed(r, ms)
    }

    private fun cancelPending() {
        unmute?.let { main.removeCallbacks(it) }
        unmute = null
    }

    private fun doUnmute(c: Context) {
        unmute = null
        if (!mutedByUs) return
        try { am(c).adjustStreamVolume(STREAM, AudioManager.ADJUST_UNMUTE, 0) } catch (_: Throwable) {}
        mutedByUs = false
        c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(KEY, false).apply()
    }
}
