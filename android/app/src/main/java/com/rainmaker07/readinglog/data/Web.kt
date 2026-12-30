package com.rainmaker07.readinglog.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Fetches what the catalogues answer. */
object Web {
    suspend fun get(address: String): ByteArray = withContext(Dispatchers.IO) {
        val connection = URL(address).openConnection() as HttpURLConnection
        try {
            connection.connectTimeout = 15_000
            connection.readTimeout = 15_000
            connection.setRequestProperty("User-Agent", "ReadingLog")
            if (connection.responseCode != 200) throw IOException("${connection.url.host} answered ${connection.responseCode}")
            connection.inputStream.use { it.readBytes() }
        } finally {
            connection.disconnect()
        }
    }

    /** A picture, or null if it can't be reached. */
    suspend fun picture(address: String): ByteArray? = try {
        get(address)
    } catch (e: IOException) {
        null
    }
}
