package com.example.comic_shelf

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import java.io.File
import java.io.IOException
import java.security.MessageDigest

/**
 * Inspects a user-selected extension APK without installing or loading its code.
 *
 * APK signatures authenticate the package publisher; they do not establish that
 * extension code is safe. Runtime loading remains deliberately disabled.
 */
class ExtensionPackageInspector(private val context: Context) {
    companion object {
        const val MAX_APK_BYTES = 100L * 1024L * 1024L
        private const val TRUST_PREFS = "extension_signer_trust_v1"
        private const val ABI_VERSION_KEY = "com.comicshelf.extension.api_version"
        private const val SOURCE_CLASS_KEY = "com.comicshelf.extension.source_class"
        private const val SOURCE_FACTORY_KEY = "com.comicshelf.extension.source_factory"
        private const val EXTENSION_NAME_KEY = "com.comicshelf.extension.name"
        private const val LANGUAGE_KEY = "com.comicshelf.extension.language"
        private const val CAPABILITIES_KEY = "com.comicshelf.extension.capabilities"
        private const val WARNING_KEY = "com.comicshelf.extension.warning"
        const val SUPPORTED_API_VERSION = 1
    }

    private val preferences = context.getSharedPreferences(TRUST_PREFS, Context.MODE_PRIVATE)

    fun inspect(uri: Uri): Map<String, Any?> {
        val apk = File(context.cacheDir, "extension-inspect-${System.nanoTime()}.apk")
        try {
            val input = context.contentResolver.openInputStream(uri)
                ?: throw IOException("The selected APK could not be opened.")
            input.use { source ->
                apk.outputStream().use { destination ->
                    val buffer = ByteArray(32 * 1024)
                    var total = 0L
                    while (true) {
                        val count = source.read(buffer)
                        if (count < 0) break
                        total += count
                        if (total > MAX_APK_BYTES) {
                            throw IOException("The APK exceeds the 100 MB inspection limit.")
                        }
                        destination.write(buffer, 0, count)
                    }
                }
            }
            if (apk.length() == 0L) throw IOException("The selected APK is empty.")

            val flags = if (Build.VERSION.SDK_INT >= 28) {
                PackageManager.GET_META_DATA or PackageManager.GET_SIGNING_CERTIFICATES
            } else {
                @Suppress("DEPRECATION")
                PackageManager.GET_META_DATA or PackageManager.GET_SIGNATURES
            }
            val info = context.packageManager.getPackageArchiveInfo(apk.absolutePath, flags)
                ?: throw IOException("Android could not read this APK package.")

            val fingerprints = signerFingerprints(info)
            if (fingerprints.isEmpty()) throw IOException("The APK has no readable signing certificate.")

            info.applicationInfo?.apply {
                sourceDir = apk.absolutePath
                publicSourceDir = apk.absolutePath
            }
            val metadata = info.applicationInfo?.metaData
            val apiVersion = metadata?.getInt(ABI_VERSION_KEY, -1) ?: -1
            val sourceClass = metadata?.getString(SOURCE_CLASS_KEY)
            val sourceFactory = metadata?.getString(SOURCE_FACTORY_KEY)
            val hasSourceEntryPoint = !sourceClass.isNullOrBlank() || !sourceFactory.isNullOrBlank()
            val compatible = apiVersion == SUPPORTED_API_VERSION && hasSourceEntryPoint
            val trusted = fingerprints.all(::isSignerTrusted)
            val appLabel = info.applicationInfo?.loadLabel(context.packageManager)?.toString()
            val extensionName = metadata?.getString(EXTENSION_NAME_KEY)
                ?.takeIf { it.isNotBlank() } ?: appLabel ?: info.packageName

            return mapOf<String, Any?>(
                "packageName" to info.packageName,
                "name" to extensionName,
                "versionName" to info.versionName,
                "versionCode" to packageVersionCode(info),
                "apiVersion" to apiVersion,
                "supportedApiVersion" to SUPPORTED_API_VERSION,
                "language" to (metadata?.getString(LANGUAGE_KEY) ?: "und"),
                "capabilities" to (metadata?.getString(CAPABILITIES_KEY)
                    ?.split(",")?.map { it.trim() }?.filter { it.isNotEmpty() } ?: emptyList<String>()),
                "contentWarning" to metadata?.getString(WARNING_KEY),
                "sourceClassDeclared" to !sourceClass.isNullOrBlank(),
                "sourceFactoryDeclared" to !sourceFactory.isNullOrBlank(),
                "signerFingerprints" to fingerprints,
                "signerTrusted" to trusted,
                "compatible" to compatible,
                "runtimeEnabled" to false,
                "status" to when {
                    !compatible -> "incompatible"
                    trusted -> "trusted_not_loaded"
                    else -> "requires_trust"
                },
                "securityNotice" to "A trusted signature identifies the publisher; it does not prove the APK is safe. This prototype does not install or execute extension code."
            )
        } finally {
            apk.delete()
        }
    }

    fun trustSigner(fingerprint: String) {
        require(SignerFingerprint.isValid(fingerprint)) { "Invalid SHA-256 signer fingerprint." }
        val trusted = preferences.getStringSet("fingerprints", emptySet())?.toMutableSet()
            ?: mutableSetOf()
        trusted.add(fingerprint.uppercase())
        preferences.edit().putStringSet("fingerprints", trusted).apply()
    }

    fun revokeSigner(fingerprint: String) {
        require(SignerFingerprint.isValid(fingerprint)) { "Invalid SHA-256 signer fingerprint." }
        val trusted = preferences.getStringSet("fingerprints", emptySet())?.toMutableSet()
            ?: mutableSetOf()
        trusted.remove(fingerprint.uppercase())
        preferences.edit().putStringSet("fingerprints", trusted).apply()
    }

    fun listTrustedSigners(): List<String> =
        preferences.getStringSet("fingerprints", emptySet())?.toList()?.sorted() ?: emptyList()

    private fun isSignerTrusted(fingerprint: String): Boolean =
        preferences.getStringSet("fingerprints", emptySet())
            ?.contains(fingerprint.uppercase()) == true

    private fun signerFingerprints(info: PackageInfo): List<String> {
        val signatures = if (Build.VERSION.SDK_INT >= 28) {
            info.signingInfo?.apkContentsSigners?.toList().orEmpty()
        } else {
            @Suppress("DEPRECATION")
            info.signatures?.toList().orEmpty()
        }
        return signatures.map { SignerFingerprint.sha256(it.toByteArray()) }.distinct().sorted()
    }

    private fun packageVersionCode(info: PackageInfo): Long =
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
}

object SignerFingerprint {
    fun sha256(certificateBytes: ByteArray): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(certificateBytes)
        return digest.joinToString(":") { "%02X".format(it.toInt() and 0xFF) }
    }

    fun isValid(value: String): Boolean =
        value.matches(Regex("(?i)^([0-9a-f]{2}:){31}[0-9a-f]{2}$"))
}
