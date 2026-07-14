package com.snaprescue.app

import android.content.Intent
import android.content.IntentSender
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Hosts the Flutter engine and wires the OS-media-trash MethodChannel.
 *
 * The channel name is fixed at 'snap_rescue/trash' and is the ONLY native
 * surface this app exposes. It never touches other apps' sandboxed data, root
 * binaries, or raw block devices — it delegates to [TrashQueryHandler], which
 * only uses the public MediaStore trash APIs.
 */
class MainActivity : FlutterActivity() {

    private val channelName = "snap_rescue/trash"
    private lateinit var trashHandler: TrashQueryHandler

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        )
        trashHandler = TrashQueryHandler(this)

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "isTrashQuerySupported" -> {
                    result.success(trashHandler.isTrashQuerySupported())
                }
                "queryTrash" -> {
                    trashHandler.queryTrash(result)
                }
                "requestUntrash" -> {
                    val uri = call.argument<String>("uri")
                    if (uri == null) {
                        result.error(
                            "INVALID_ARGS",
                            "Missing 'uri' for requestUntrash",
                            null
                        )
                    } else {
                        trashHandler.requestUntrash(uri, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Launches a system consent [IntentSender] (from createTrashRequest) and
     * routes the user's decision back to the pending Flutter [result].
     */
    fun launchConsent(sender: IntentSender, requestCode: Int) {
        startIntentSenderForResult(sender, requestCode, null, 0, 0, 0)
    }

    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ) {
        super.onActivityResult(requestCode, resultCode, data)
        trashHandler.onConsentResult(requestCode, resultCode)
    }
}
