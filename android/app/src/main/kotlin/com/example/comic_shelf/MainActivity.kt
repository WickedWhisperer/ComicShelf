package com.example.comic_shelf

import android.content.Intent
import android.database.Cursor
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private companion object {
        const val CHANNEL = "com.comicshelf/storage"
        const val PICK_FILES_REQUEST = 7410
        const val PICK_FOLDER_REQUEST = 7411
        const val PICK_EXTENSION_APK_REQUEST = 7412
        const val SAVE_BACKUP_REQUEST = 7413
        const val MAX_FOLDER_RESULTS = 2000
        const val MAX_FOLDER_VISITED_DOCUMENTS = 10000
        const val MAX_FOLDER_DEPTH = 16
    }

    private val ioExecutor = Executors.newSingleThreadExecutor()
    private var pendingPickerResult: MethodChannel.Result? = null
    private var pendingBackupBytes: ByteArray? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ComicSourceBridgeContract.CHANNEL)
            .setMethodCallHandler { call, result ->
                val sourceId = call.argument<String>("sourceId")
                val key = call.argument<String>("key")
                when (call.method) {
                    "getBridgeInfo" -> result.success(mapOf(
                        "apiVersion" to ComicSourceBridgeContract.API_VERSION,
                        "platform" to "android",
                        "nativeExtensionsEnabled" to false,
                        "extensionInspectionEnabled" to true,
                        "extensionRuntimeMode" to "inspection_only"
                    ))
                    "pickExtensionApk" -> launchPicker(
                        Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/vnd.android.package-archive", "application/octet-stream")
                            )
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        },
                        PICK_EXTENSION_APK_REQUEST,
                        result
                    )
                    "trustExtensionSigner" -> {
                        val fingerprint = call.argument<String>("fingerprint")
                        if (fingerprint.isNullOrBlank()) {
                            result.error("invalid_arguments", "A signer fingerprint is required.", null)
                        } else {
                            try {
                                ExtensionPackageInspector(this).trustSigner(fingerprint)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("trust_failed", error.message, null)
                            }
                        }
                    }
                    "revokeExtensionSigner" -> {
                        val fingerprint = call.argument<String>("fingerprint")
                        if (fingerprint.isNullOrBlank()) {
                            result.error("invalid_arguments", "A signer fingerprint is required.", null)
                        } else {
                            try {
                                ExtensionPackageInspector(this).revokeSigner(fingerprint)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("revoke_failed", error.message, null)
                            }
                        }
                    }
                    "listTrustedExtensionSigners" -> result.success(
                        ExtensionPackageInspector(this).listTrustedSigners()
                    )
                    "readCredential" -> {
                        if (sourceId.isNullOrBlank() || key.isNullOrBlank()) {
                            result.error("invalid_arguments", "Source and credential key are required.", null)
                        } else {
                            try { result.success(SourceCredentialVault(this).read(sourceId, key)) }
                            catch (error: Exception) { result.error("credential_read_failed", error.message, null) }
                        }
                    }
                    "writeCredential" -> {
                        val value = call.argument<String>("value")
                        if (sourceId.isNullOrBlank() || key.isNullOrBlank() || value == null) {
                            result.error("invalid_arguments", "Source, key and value are required.", null)
                        } else {
                            try {
                                SourceCredentialVault(this).write(sourceId, key, value)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error("credential_write_failed", error.message, null)
                            }
                        }
                    }
                    "deleteCredential" -> {
                        if (sourceId.isNullOrBlank() || key.isNullOrBlank()) {
                            result.error("invalid_arguments", "Source and credential key are required.", null)
                        } else {
                            SourceCredentialVault(this).delete(sourceId, key)
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickComicFiles" -> launchPicker(
                        Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf(
                                    "application/zip",
                                    "application/x-cbz",
                                    "application/octet-stream"
                                )
                            )
                            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                            )
                        },
                        PICK_FILES_REQUEST,
                        result
                    )
                    "pickComicFolder" -> launchPicker(
                        Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                            )
                        },
                        PICK_FOLDER_REQUEST,
                        result
                    )
                    "copyUriToCache" -> copyUriToCache(call.arguments, result)
                    "saveBackup" -> {
                        val values = call.arguments as? Map<*, *>
                        val bytes = values?.get("bytes") as? ByteArray
                        val fileName = values?.get("fileName") as? String
                        if (bytes == null || bytes.isEmpty() || bytes.size > 64 * 1024 * 1024 ||
                            fileName.isNullOrBlank() || !fileName.endsWith(".comicvault", true)) {
                            result.error("invalid_backup", "A valid ComicShelf backup is required.", null)
                        } else {
                            pendingBackupBytes = bytes
                            launchPicker(
                                Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                    addCategory(Intent.CATEGORY_OPENABLE)
                                    type = "application/zip"
                                    putExtra(Intent.EXTRA_TITLE, fileName)
                                    addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                                },
                                SAVE_BACKUP_REQUEST,
                                result
                            )
                        }
                    }
                    "deleteCachedFile" -> deleteCachedFile(call.arguments, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun launchPicker(
        intent: Intent,
        requestCode: Int,
        result: MethodChannel.Result
    ) {
        if (pendingPickerResult != null) {
            if (requestCode == SAVE_BACKUP_REQUEST) pendingBackupBytes = null
            result.error("picker_busy", "A document picker is already open.", null)
            return
        }
        pendingPickerResult = result
        try {
            startActivityForResult(intent, requestCode)
        } catch (error: Exception) {
            pendingPickerResult = null
            if (requestCode == SAVE_BACKUP_REQUEST) pendingBackupBytes = null
            result.error("picker_unavailable", error.message, null)
        }
    }

    @Deprecated("The FlutterActivity result callback is used for the SAF picker.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_FILES_REQUEST && requestCode != PICK_FOLDER_REQUEST &&
            requestCode != PICK_EXTENSION_APK_REQUEST && requestCode != SAVE_BACKUP_REQUEST) {
            return
        }

        val callback = pendingPickerResult ?: return
        pendingPickerResult = null

        if (resultCode != RESULT_OK || data == null) {
            if (requestCode == PICK_EXTENSION_APK_REQUEST) callback.success(null)
            else if (requestCode == SAVE_BACKUP_REQUEST) {
                pendingBackupBytes = null
                callback.success(false)
            } else callback.success(emptyList<Map<String, Any?>>())
            return
        }

        if (requestCode == SAVE_BACKUP_REQUEST) {
            val target = data.data
            val bytes = pendingBackupBytes
            pendingBackupBytes = null
            if (target == null || bytes == null) {
                callback.error("backup_target_unavailable", "No backup destination was selected.", null)
                return
            }
            ioExecutor.execute {
                try {
                    val output = contentResolver.openOutputStream(target, "w")
                        ?: throw IOException("The selected backup destination cannot be written.")
                    output.use { stream ->
                        stream.write(bytes)
                        stream.flush()
                    }
                    runOnUiThread { callback.success(true) }
                } catch (error: Exception) {
                    runOnUiThread { callback.error("backup_export_failed", error.message, null) }
                }
            }
            return
        }

        if (requestCode == PICK_EXTENSION_APK_REQUEST) {
            val apkUri = data.data
            if (apkUri == null) {
                callback.error("invalid_apk", "No APK was selected.", null)
                return
            }
            ioExecutor.execute {
                try {
                    val inspected = ExtensionPackageInspector(this).inspect(apkUri)
                    runOnUiThread { callback.success(inspected) }
                } catch (error: Exception) {
                    runOnUiThread { callback.error("apk_inspection_failed", error.message, null) }
                }
            }
            return
        }

        if (requestCode == PICK_FILES_REQUEST) {
            val uris = mutableListOf<Uri>()
            data.clipData?.let { clip ->
                for (index in 0 until clip.itemCount) {
                    clip.getItemAt(index).uri?.let(uris::add)
                }
            }
            if (uris.isEmpty()) data.data?.let(uris::add)

            val readFlags = data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
            val documents = uris.distinct().mapNotNull { uri ->
                val persisted = persistReadPermission(uri, readFlags)
                documentMetadata(uri, persisted)
            }
            callback.success(documents)
            return
        }

        val treeUri = data.data
        if (treeUri == null) {
            callback.success(emptyList<Map<String, Any?>>())
            return
        }

        val treePermissionPersisted = persistReadPermission(
            treeUri,
            data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION
        )
        ioExecutor.execute {
            try {
                val documents = scanTree(treeUri, treePermissionPersisted)
                runOnUiThread { callback.success(documents) }
            } catch (error: Exception) {
                runOnUiThread {
                    callback.error("folder_scan_failed", error.message, null)
                }
            }
        }
    }

    private fun persistReadPermission(uri: Uri, resultFlags: Int): Boolean {
        val readFlag = Intent.FLAG_GRANT_READ_URI_PERMISSION
        if (resultFlags and readFlag == 0) return false
        return try {
            contentResolver.takePersistableUriPermission(uri, readFlag)
            true
        } catch (_: SecurityException) {
            false
        } catch (_: IllegalArgumentException) {
            false
        }
    }

    private fun documentMetadata(uri: Uri, persisted: Boolean): Map<String, Any?>? {
        var cursor: Cursor? = null
        return try {
            cursor = contentResolver.query(
                uri,
                arrayOf(
                    OpenableColumns.DISPLAY_NAME,
                    OpenableColumns.SIZE
                ),
                null,
                null,
                null
            )
            if (cursor == null || !cursor.moveToFirst()) return null
            val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
            val name = if (nameIndex >= 0) cursor.getString(nameIndex) else null
            if (name.isNullOrBlank()) return null
            mapOf(
                "uri" to uri.toString(),
                "name" to name,
                "size" to if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                    cursor.getLong(sizeIndex)
                } else null,
                "lastModified" to null,
                "persisted" to persisted
            )
        } catch (_: Exception) {
            null
        } finally {
            cursor?.close()
        }
    }

    private fun scanTree(
        treeUri: Uri,
        persisted: Boolean
    ): List<Map<String, Any?>> {
        val rootId = DocumentsContract.getTreeDocumentId(treeUri)
        val results = mutableListOf<Map<String, Any?>>()
        val state = FolderScanState()
        scanChildren(treeUri, rootId, 0, persisted, state, results)
        return results
    }

    private fun scanChildren(
        treeUri: Uri,
        parentDocumentId: String,
        depth: Int,
        persisted: Boolean,
        state: FolderScanState,
        results: MutableList<Map<String, Any?>>
    ) {
        if (depth > MAX_FOLDER_DEPTH || results.size >= MAX_FOLDER_RESULTS) return
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            treeUri,
            parentDocumentId
        )
        val projection = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_MIME_TYPE,
            DocumentsContract.Document.COLUMN_SIZE
        )
        contentResolver.query(childrenUri, projection, null, null, null)?.use { cursor ->
            val idColumn = cursor.getColumnIndex(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID
            )
            val nameColumn = cursor.getColumnIndex(
                DocumentsContract.Document.COLUMN_DISPLAY_NAME
            )
            val mimeColumn = cursor.getColumnIndex(
                DocumentsContract.Document.COLUMN_MIME_TYPE
            )
            val sizeColumn = cursor.getColumnIndex(
                DocumentsContract.Document.COLUMN_SIZE
            )

            while (cursor.moveToNext() &&
                results.size < MAX_FOLDER_RESULTS &&
                state.visitedDocuments < MAX_FOLDER_VISITED_DOCUMENTS
            ) {
                state.visitedDocuments++
                if (idColumn < 0 || nameColumn < 0 || mimeColumn < 0) continue
                val documentId = cursor.getString(idColumn) ?: continue
                val name = cursor.getString(nameColumn) ?: continue
                val mime = cursor.getString(mimeColumn) ?: ""
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    scanChildren(treeUri, documentId, depth + 1, persisted, state, results)
                } else if (name.endsWith(".cbz", true) || name.endsWith(".zip", true)) {
                    val uri = DocumentsContract.buildDocumentUriUsingTree(
                        treeUri,
                        documentId
                    )
                    results.add(
                        mapOf(
                            "uri" to uri.toString(),
                            "name" to name,
                            "size" to if (sizeColumn >= 0 && !cursor.isNull(sizeColumn)) {
                                cursor.getLong(sizeColumn)
                            } else null,
                            "lastModified" to null,
                            "persisted" to persisted
                        )
                    )
                }
            }
        }
    }

    private class FolderScanState(var visitedDocuments: Int = 0)

    private fun copyUriToCache(
        arguments: Any?,
        result: MethodChannel.Result
    ) {
        val values = arguments as? Map<*, *>
        val uriString = values?.get("uri") as? String
        val maximumBytes = (values?.get("maximumBytes") as? Number)?.toLong()
            ?: 512L * 1024L * 1024L
        if (uriString.isNullOrBlank() || maximumBytes <= 0) {
            result.error("invalid_arguments", "A document URI is required.", null)
            return
        }

        ioExecutor.execute {
            var outputFile: File? = null
            try {
                val uri = Uri.parse(uriString)
                val name = queryDisplayName(uri) ?: "comic-import.cbz"
                val temporaryFile = File(cacheDir, "comic-import-${UUID.randomUUID()}.tmp")
                outputFile = temporaryFile
                val input = contentResolver.openInputStream(uri)
                    ?: throw IOException("The selected document is no longer available.")
                var total = 0L
                input.use { source ->
                    FileOutputStream(temporaryFile).use { destination ->
                        val buffer = ByteArray(64 * 1024)
                        while (true) {
                            val count = source.read(buffer)
                            if (count < 0) break
                            total += count
                            if (total > maximumBytes) {
                                throw IOException("The comic exceeds the import size limit.")
                            }
                            destination.write(buffer, 0, count)
                        }
                        destination.fd.sync()
                    }
                }
                val response = mapOf(
                    "path" to temporaryFile.absolutePath,
                    "name" to name,
                    "size" to total
                )
                runOnUiThread { result.success(response) }
            } catch (error: Exception) {
                outputFile?.delete()
                runOnUiThread {
                    result.error("copy_failed", error.message, null)
                }
            }
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        contentResolver.query(
            uri,
            arrayOf(OpenableColumns.DISPLAY_NAME),
            null,
            null,
            null
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) return cursor.getString(index)
            }
        }
        return null
    }

    private fun deleteCachedFile(arguments: Any?, result: MethodChannel.Result) {
        val path = (arguments as? Map<*, *>)?.get("path") as? String
        if (path.isNullOrBlank()) {
            result.error("invalid_arguments", "A cache path is required.", null)
            return
        }
        val file = File(path).canonicalFile
        val cacheRoot = cacheDir.canonicalFile
        if (file.parentFile != cacheRoot || !file.name.startsWith("comic-import-")) {
            result.error("invalid_path", "The requested file is not an import cache file.", null)
            return
        }
        file.delete()
        result.success(null)
    }

    override fun onDestroy() {
        ioExecutor.shutdown()
        super.onDestroy()
    }
}
