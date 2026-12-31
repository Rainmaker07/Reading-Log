package com.rainmaker07.readinglog.data

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.LruCache
import com.rainmaker07.readinglog.model.CoverColor
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.IOException
import java.util.UUID

/** Cover images, kept as files and decoded once at about the size they are shown. */
class Covers(context: Context) {
    private val folder = File(context.filesDir, "covers")
    private val cache = object : LruCache<String, Bitmap>(24 * 1024 * 1024) {
        override fun sizeOf(key: String, value: Bitmap) = value.byteCount
    }

    fun cached(key: String): Bitmap? = cache.get(key)

    /** Saves an image under a new name, or gives null if the phone is full. */
    suspend fun save(data: ByteArray): String? = withContext(Dispatchers.IO) {
        val name = UUID.randomUUID().toString() + ".jpg"
        try {
            folder.mkdirs()
            File(folder, name).writeBytes(data)
            name
        } catch (e: IOException) {
            File(folder, name).delete()
            null
        }
    }

    /** For backups, which hold the covers under their own names. */
    fun read(name: String): ByteArray? = File(folder, name).takeIf { it.exists() }?.readBytes()

    fun write(name: String, data: ByteArray) {
        folder.mkdirs()
        File(folder, name).writeBytes(data)
    }

    fun delete(name: String?) {
        if (name != null) File(folder, name).delete()
    }

    /** A saved cover at about thumbnail size, read at once. */
    fun small(name: String): Bitmap? = File(folder, name).takeIf { it.exists() }?.let { decode(it.readBytes(), 60) }

    suspend fun saved(name: String, width: Int): Bitmap? = load("$name@$width", width) { File(folder, name).takeIf { it.exists() }?.readBytes() }

    /** A small cover for a search result. */
    suspend fun found(address: String, width: Int): Bitmap? = load("$address@$width", width) { Web.picture(address) }

    private suspend fun load(key: String, width: Int, read: suspend () -> ByteArray?): Bitmap? =
        cache.get(key) ?: withContext(Dispatchers.IO) {
            val data = try { read() } catch (e: IOException) { null }
            data?.let { decode(it, width) }
        }?.also { cache.put(key, it) }

    companion object {
        fun decode(data: ByteArray, width: Int): Bitmap? {
            val size = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(data, 0, data.size, size)
            if (size.outWidth <= 0) return null
            var sample = 1
            while (size.outWidth / (sample * 2) >= width) sample *= 2
            return BitmapFactory.decodeByteArray(data, 0, data.size, BitmapFactory.Options().apply { inSampleSize = sample })
        }

        fun color(of: Bitmap): CoverColor {
            val small = Bitmap.createScaledBitmap(of, 16, 16, true)
            val pixels = IntArray(256)
            small.getPixels(pixels, 0, 16, 0, 0, 16, 16)
            return CoverColor.of(pixels)
        }
    }
}
