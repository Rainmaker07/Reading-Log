package com.rainmaker07.readinglog.ui

import android.graphics.Bitmap
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.rainmaker07.readinglog.data.Audible
import com.rainmaker07.readinglog.data.Covers
import com.rainmaker07.readinglog.data.GoogleBooks
import com.rainmaker07.readinglog.data.OpenLibrary
import com.rainmaker07.readinglog.data.Web
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import org.json.JSONException
import java.io.IOException

private class Found(val artwork: List<String>, val editions: List<String>)

/** Each catalogue adds what it has, and one that fails leaves the others. */
private suspend fun findCovers(title: String, author: String): Found = coroutineScope {
    suspend fun <T> quietly(find: suspend () -> List<T>): List<T> = try {
        find()
    } catch (e: IOException) {
        emptyList()
    } catch (e: JSONException) {
        emptyList()
    }
    val heard = async { quietly { Audible.search("$title $author") } }
    val sold = async { quietly { GoogleBooks.covers(title, author) } }
    val older = quietly { OpenLibrary.editionCovers(title, author) }.map { OpenLibrary.coverUrl(it, isLarge = false) }
    val artwork = heard.await().mapNotNull { it.coverUrl }.distinct().take(9)
    Found(artwork, (sold.await().take(9) + older).distinct() - artwork.toSet())
}

@Composable
fun CoverPickerScreen(model: AppModel, screen: Screen.PickCover) {
    val found by produceState<Found?>(null) { value = findCovers(screen.title, screen.author) }
    var loading by remember { mutableStateOf<String?>(null) }
    var problem by remember { mutableStateOf(false) }
    val scope = rememberCoroutineScope()

    fun use(address: String) {
        if (loading != null) return
        loading = address
        scope.launch {
            // Open Library keeps a larger one than the thumbnail.
            val data = Web.picture(address.replace("-M.jpg", "-L.jpg"))
            loading = null
            if (data == null || Covers.decode(data, 100) == null) problem = true
            else {
                screen.onPick(data)
                model.back()
            }
        }
    }

    Sheet("Cover", model::back) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
            if (problem) Text("That picture can't be used. Try another one.", color = MaterialTheme.colorScheme.error)
            val all = found
            if (all == null) Box(Modifier.fillMaxWidth().padding(32.dp), Alignment.Center) { CircularProgressIndicator() }
            else {
                if (all.artwork.isNotEmpty()) {
                    SectionTitle("Audiobook artwork")
                    CoverGrid(model, all.artwork, "Audiobook cover", 1f, loading, ::use)
                }
                SectionTitle("Book editions")
                if (all.editions.isEmpty()) Text("No other covers found. Check your connection, or keep the one you have.", color = quiet)
                else CoverGrid(model, all.editions, "Cover", 2f / 3f, loading, ::use)
            }
        }
    }
}

@Composable
private fun CoverGrid(model: AppModel, addresses: List<String>, name: String, ratio: Float, loading: String?, onPick: (String) -> Unit) {
    for ((r, row) in addresses.chunked(3).withIndex()) Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(12.dp)) {
        for ((i, address) in row.withIndex()) {
            val image by produceState<Bitmap?>(null, address) { value = model.covers.found(address, 300) }
            Box(
                Modifier.weight(1f).aspectRatio(ratio).clip(RoundedCornerShape(11.dp)).background(MaterialTheme.colorScheme.surfaceVariant)
                    .clickable(role = Role.Button) { onPick(address) }.semantics { contentDescription = "$name ${r * 3 + i + 1}" },
                Alignment.Center,
            ) {
                image?.let { Image(it.asImageBitmap(), null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop) }
                if (loading == address) CircularProgressIndicator()
            }
        }
        repeat(3 - row.size) { Box(Modifier.weight(1f)) }
    }
}
