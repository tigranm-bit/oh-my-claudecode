package com.snaprescue.app

import android.app.Activity
import android.content.ContentResolver
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.MediaStore
import io.flutter.plugin.common.MethodChannel

/**
 * Queries and restores media from the OS-managed trash using ONLY the public
 * MediaStore trash APIs (Android 11+ / API 30+).
 *
 * Honesty & safety invariants:
 *  - No raw-disk or block-device access, no root/su, no reading other apps'
 *    sandboxed storage.
 *  - Untrash always goes through MediaStore.createTrashRequest, which surfaces
 *    the system consent dialog. The app cannot untrash silently.
 *  - On API < 30 every method degrades to "unsupported"/empty.
 */
class TrashQueryHandler(private val activity: MainActivity) {

    private val resolver: ContentResolver = activity.contentResolver
    private val untrashRequestCode = 0xA1
    private var pendingUntrashResult: MethodChannel.Result? = null

    /** True only on API 30+, where the MediaStore trash bucket exists. */
    fun isTrashQuerySupported(): Boolean {
        return Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
    }

    /**
     * Queries trashed images and videos and returns a list of maps to Dart.
     * Returns an empty list on unsupported devices instead of failing.
     */
    fun queryTrash(result: MethodChannel.Result) {
        if (!isTrashQuerySupported()) {
            result.success(emptyList<Map<String, Any?>>())
            return
        }
        try {
            val items = ArrayList<Map<String, Any?>>()
            items.addAll(queryCollection(imagesCollection()))
            items.addAll(queryCollection(videoCollection()))
            result.success(items)
        } catch (e: SecurityException) {
            // No permission to see the trash — degrade to empty + explanation.
            result.success(emptyList<Map<String, Any?>>())
        } catch (e: Exception) {
            result.success(emptyList<Map<String, Any?>>())
        }
    }

    private fun queryCollection(collection: Uri): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val projection = arrayOf(
            MediaStore.MediaColumns._ID,
            MediaStore.MediaColumns.MIME_TYPE,
            MediaStore.MediaColumns.SIZE,
            MediaStore.MediaColumns.DATE_MODIFIED
        )

        // MATCH_ONLY -> return ONLY trashed items from this collection.
        val queryArgs = Bundle().apply {
            putInt(
                MediaStore.QUERY_ARG_MATCH_TRASHED,
                MediaStore.MATCH_ONLY
            )
        }

        resolver.query(collection, projection, queryArgs, null)?.use { cursor ->
            val idCol = cursor.getColumnIndexOrThrow(MediaStore.MediaColumns._ID)
            val mimeCol =
                cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.MIME_TYPE)
            val sizeCol =
                cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.SIZE)
            val dateCol =
                cursor.getColumnIndexOrThrow(MediaStore.MediaColumns.DATE_MODIFIED)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(idCol)
                val contentUri = Uri.withAppendedPath(collection, id.toString())
                out.add(
                    mapOf(
                        "uri" to contentUri.toString(),
                        "mimeType" to cursor.getString(mimeCol),
                        "size" to cursor.getLong(sizeCol),
                        // DATE_MODIFIED is in seconds; expose millis to Dart.
                        "dateModified" to cursor.getLong(dateCol) * 1000L
                    )
                )
            }
        }
        return out
    }

    /**
     * Requests the OS to untrash [uriString] via createTrashRequest(false).
     * Surfaces the system consent dialog; the Dart [result] is completed from
     * [onConsentResult] once the user decides.
     */
    fun requestUntrash(uriString: String, result: MethodChannel.Result) {
        if (!isTrashQuerySupported()) {
            result.success(false)
            return
        }
        if (pendingUntrashResult != null) {
            result.error(
                "BUSY",
                "Another untrash request is already awaiting consent.",
                null
            )
            return
        }
        try {
            val uri = Uri.parse(uriString)
            // trashed = false -> restore the item out of the trash.
            val pendingIntent =
                MediaStore.createTrashRequest(resolver, listOf(uri), false)
            pendingUntrashResult = result
            activity.launchConsent(
                pendingIntent.intentSender,
                untrashRequestCode
            )
        } catch (e: Exception) {
            pendingUntrashResult = null
            result.success(false)
        }
    }

    /** Routes the system consent decision back to the pending Dart result. */
    fun onConsentResult(requestCode: Int, resultCode: Int) {
        if (requestCode != untrashRequestCode) return
        val result = pendingUntrashResult ?: return
        pendingUntrashResult = null
        result.success(resultCode == Activity.RESULT_OK)
    }

    private fun imagesCollection(): Uri {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        }
    }

    private fun videoCollection(): Uri {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Video.Media.EXTERNAL_CONTENT_URI
        }
    }
}
