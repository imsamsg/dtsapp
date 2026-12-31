package com.dtsretail.dtsretail_app

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.annotation.Keep
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors
import kotlin.math.log10
import kotlin.math.max

internal class TinyAsrBridge(context: Context, messenger: BinaryMessenger) {
    private companion object {
        const val SAMPLE_RATE = 16_000
        const val FRAME_SAMPLES = 320
        const val MAX_LISTEN_MS = 20_000L
        const val MAX_END_OF_TURN_SILENCE_MS = 3_000L
        const val QUIET_LEVEL = 30.0
    }

    private class Session(val id: Int, val result: MethodChannel.Result) {
        @Volatile var stop = false
        @Volatile var cancel = false
        @Volatile var timedOut = false
        val cancelResults = mutableListOf<MethodChannel.Result>()
        private var recorder: AudioRecord? = null

        @Synchronized
        fun startCapture(input: AudioRecord): Boolean {
            if (cancel || stop) return false
            recorder = input
            input.startRecording()
            return input.recordingState == AudioRecord.RECORDSTATE_RECORDING
        }

        @Synchronized
        fun stopCapture() {
            val input = recorder ?: return
            try {
                if (input.recordingState == AudioRecord.RECORDSTATE_RECORDING) input.stop()
            } catch (_: IllegalStateException) {
                // Android may already have stopped capture.
            }
        }

        @Synchronized
        fun releaseCapture(input: AudioRecord) {
            stopCapture()
            recorder = null
            input.release()
        }
    }

    private val app = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val channel = MethodChannel(messenger, "dtsretail/tinyasr")
    private var current: Session? = null
    private var foreground = false
    private var closed = false
    // Owned exclusively by the serial worker; reused for warm captures.
    private var cachedModels = 0L

    init {
        channel.setMethodCallHandler { call, result ->
            val id = call.argument<Number>("id")?.toInt()
            when (call.method) {
                "start" -> {
                    if (current != null) {
                        result.error("capture_busy", "A recognition session is still closing", null)
                    } else if (id == null || closed || !foreground ||
                        ContextCompat.checkSelfPermission(app, Manifest.permission.RECORD_AUDIO) !=
                        PackageManager.PERMISSION_GRANTED
                    ) {
                        result.success(false)
                    } else {
                        val phrases = call.argument<List<*>>("phrases")
                            .orEmpty().filterIsInstance<String>().take(32)
                        val session = Session(id, result)
                        current = session
                        worker.execute { listen(session, phrases) }
                    }
                }
                "stop" -> {
                    current?.takeIf { it.id == id }?.let {
                        it.stop = true
                        it.stopCapture()
                    }
                    result.success(null)
                }
                "cancel" -> {
                    val session = current?.takeIf { it.id == id }
                    if (session == null) {
                        result.success(null)
                    } else {
                        session.cancel = true
                        session.cancelResults.add(result)
                        session.stopCapture()
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun resume() {
        foreground = true
    }

    fun pause() {
        foreground = false
        current?.let {
            it.cancel = true
            it.stopCapture()
        }
    }

    fun close() {
        if (closed) return
        pause()
        closed = true
        channel.setMethodCallHandler(null)
        worker.execute {
            if (cachedModels != 0L) {
                TinyAsrNative.freeModels(cachedModels)
                cachedModels = 0L
            }
        }
        worker.shutdown()
    }

    private fun event(session: Session, kind: String, vararg fields: Pair<String, Any>) {
        main.post {
            if (current === session && !closed && !session.cancel) {
                channel.invokeMethod("event", mapOf("id" to session.id, "kind" to kind, *fields))
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun listen(session: Session, phrases: List<String>) {
        var decoder = 0L
        var recorder: AudioRecord? = null
        var resultPosted = false
        var failure: String? = null
        var finalText = ""
        try {
            if (!TinyAsrNative.available || session.cancel || session.stop) return
            if (cachedModels == 0L) {
                val model = stageModel("model.tzf")
                val vad = stageModel("silero_vad.onnx")
                if (session.cancel || session.stop) return
                cachedModels = TinyAsrNative.loadModels(model.path.toByteArray(), vad.path.toByteArray())
            }
            if (cachedModels == 0L || session.cancel || session.stop) return
            decoder = TinyAsrNative.open(
                cachedModels,
                phrases.joinToString("\n").toByteArray()
            )
            if (decoder == 0L || session.cancel || session.stop) return
            val minimumBuffer = AudioRecord.getMinBufferSize(
                SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT
            )
            if (minimumBuffer <= 0) return
            val input = AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                max(minimumBuffer, FRAME_SAMPLES * 8)
            )
            recorder = input
            if (input.state != AudioRecord.STATE_INITIALIZED || !session.startCapture(input)) return
            resultPosted = true
            main.post { session.result.success(true) }
            main.postAtTime(
                {
                    if (!session.stop && !session.cancel) {
                        session.timedOut = true
                        session.stopCapture()
                    }
                },
                session,
                SystemClock.uptimeMillis() + MAX_LISTEN_MS
            )

            val samples = ShortArray(FRAME_SAMPLES)
            val transcript = Transcript(session)
            val started = SystemClock.elapsedRealtime()
            var lastVoice = started
            var lastLevel = started
            while (!session.cancel && !session.stop && !session.timedOut) {
                val now = SystemClock.elapsedRealtime()
                if (now - started >= MAX_LISTEN_MS) {
                    session.timedOut = true
                    break
                }
                val count = input.read(samples, 0, samples.size)
                if (session.cancel || session.stop || session.timedOut) break
                if (count < 0) throw IOException("AudioRecord read failed")
                if (count == 0) continue
                val level = level(samples, count)
                if (level >= QUIET_LEVEL) lastVoice = now
                if (now - lastLevel >= 80) {
                    val displayLevel = ((level - 25) / 5).coerceIn(0.0, 10.0)
                    event(session, "level", "level" to displayLevel)
                    lastLevel = now
                }
                transcript.consume(TinyAsrNative.feed(decoder, samples, count))
                if (transcript.hasText &&
                    (transcript.endOfTurn || now - lastVoice >= MAX_END_OF_TURN_SILENCE_MS)
                ) break
                if (!transcript.hasText && now - started >= 5_000L && now - lastVoice >= 2_000L) {
                    failure = "no_match"
                    break
                }
            }

            main.removeCallbacksAndMessages(session)
            recorder = null
            session.releaseCapture(input)
            if (session.timedOut) {
                failure = "speech_timeout"
            } else if (!session.cancel && failure == null) {
                transcript.consume(TinyAsrNative.finish(decoder), publish = false)
                finalText = transcript.finalText()
            }
        } catch (_: Exception) {
            failure = "TinyASR recognition failed"
        } catch (_: LinkageError) {
            failure = "TinyASR runtime unavailable"
        } finally {
            try {
                try {
                    recorder?.let(session::releaseCapture)
                } finally {
                    if (decoder != 0L) TinyAsrNative.close(decoder)
                }
            } finally {
                main.removeCallbacksAndMessages(session)
                main.post {
                    if (current === session) current = null
                    if (!resultPosted) session.result.success(false)
                    session.cancelResults.forEach { it.success(null) }
                    if (resultPosted && !closed && !session.cancel) {
                        val message = failure
                        if (message != null) {
                            channel.invokeMethod(
                                "event", mapOf("id" to session.id, "kind" to "error", "message" to message)
                            )
                        } else if (finalText.isNotEmpty()) {
                            channel.invokeMethod(
                                "event", mapOf("id" to session.id, "kind" to "text", "text" to finalText, "final" to true)
                            )
                        }
                        channel.invokeMethod("event", mapOf("id" to session.id, "kind" to "done"))
                    }
                }
            }
        }
    }

    private fun stageModel(name: String): File {
        val installedAt = app.packageManager.getPackageInfo(app.packageName, 0).lastUpdateTime
        val root = File(app.noBackupFilesDir, "tinyasr")
        val directory = File(root, installedAt.toString())
        root.listFiles()?.filter { it != directory }?.forEach { it.deleteRecursively() }
        if (!directory.isDirectory && !directory.mkdirs()) throw IOException("Model directory unavailable")
        val target = File(directory, name)
        if (target.isFile && target.length() > 0) return target
        val pending = File.createTempFile(name, ".partial", directory)
        try {
            app.assets.open("tinyasr/$name").use { input ->
                pending.outputStream().use { output -> input.copyTo(output) }
            }
            if (pending.length() == 0L || !pending.renameTo(target)) {
                throw IOException("TinyASR model staging failed")
            }
        } finally {
            pending.delete()
        }
        return target
    }

    private fun level(samples: ShortArray, count: Int): Double {
        var squareSum = 0.0
        for (index in 0 until count) {
            val sample = samples[index].toDouble()
            squareSum += sample * sample
        }
        return 10 * log10(max(1.0, squareSum / count))
    }

    private inner class Transcript(private val session: Session) {
        private val committed = StringBuilder()
        private var partial = ""
        private var lastPublished = ""
        var endOfTurn = false
            private set
        val hasText: Boolean get() = partial.isNotBlank() || committed.isNotBlank()

        fun consume(json: String, publish: Boolean = true) {
            val events = JSONArray(json)
            for (index in 0 until events.length()) {
                val update = events.getJSONObject(index)
                when (update.optString("type")) {
                    "replace", "commit" -> {
                        if (update.optString("type") == "replace") committed.clear()
                        appendWords(committed, update.optJSONArray("words"))
                        partial = ""
                    }
                    "partial" -> {
                        val suffix = StringBuilder()
                        appendWords(suffix, update.optJSONArray("open"))
                        appendWords(suffix, update.optJSONArray("tail"))
                        val updated = suffix.toString()
                        if (updated != partial) endOfTurn = false
                        partial = updated
                    }
                    "eou" -> endOfTurn = hasText && update.optDouble("p", 0.0) > 0.5
                }
            }
            if (publish) {
                val text = text()
                if (text.isNotEmpty() && text != lastPublished) {
                    lastPublished = text
                    event(session, "text", "text" to text, "final" to false)
                }
            }
        }

        fun finalText(): String = committed.toString().trim()

        private fun appendWords(destination: StringBuilder, words: JSONArray?) {
            if (words == null) return
            for (index in 0 until words.length()) {
                val word = words.getJSONObject(index)
                val text = word.optString("text")
                if (text.isEmpty()) continue
                if (destination.isNotEmpty() && !word.optBoolean("join")) destination.append(' ')
                destination.append(text)
            }
        }

        private fun text(): String = listOf(committed.toString(), partial)
            .filter { it.isNotEmpty() }.joinToString(" ").trim()
    }
}

@Keep
internal object TinyAsrNative {
    val available: Boolean = try {
        System.loadLibrary("tinyasr_bnext")
        true
    } catch (_: LinkageError) {
        false
    }

    external fun loadModels(modelPath: ByteArray, vadPath: ByteArray): Long
    external fun freeModels(handle: Long)
    external fun open(modelHandle: Long, context: ByteArray): Long
    external fun feed(decoder: Long, samples: ShortArray, count: Int): String
    external fun finish(decoder: Long): String
    external fun close(decoder: Long)
}
