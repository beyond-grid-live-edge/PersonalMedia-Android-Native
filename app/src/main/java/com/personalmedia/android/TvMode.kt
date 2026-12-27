package com.personalmedia.android

import android.app.UiModeManager
import android.content.Context
import android.content.res.Configuration
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import coil.compose.AsyncImage
import coil.request.ImageRequest

/** A third UI shell. No phone/tablet layout or native playback implementation is replaced. */
internal val LocalPmTvMode = staticCompositionLocalOf { false }

internal enum class TvDisplayMode(val setting: String, val label: String) {
    AUTO("auto", "Automatic"),
    TV("tv", "Always TV"),
    HANDHELD("handheld", "Phone / tablet");

    companion object {
        fun fromSetting(value: String?): TvDisplayMode =
            entries.firstOrNull { it.setting == value } ?: AUTO
    }
}

internal class TvDisplayModeStore(context: Context) {
    private val preferences = context.applicationContext.getSharedPreferences("personalmedia_display", Context.MODE_PRIVATE)
    fun read(): TvDisplayMode = TvDisplayMode.fromSetting(preferences.getString("tv_mode", null))
    fun save(value: TvDisplayMode): Boolean = preferences.edit().putString("tv_mode", value.setting).commit()
}

/** Generic Android televisions may have a TV feature without the Leanback launcher. */
internal fun androidReportsTelevision(context: Context): Boolean {
    val manager = context.getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
    return manager?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION ||
        context.packageManager.hasSystemFeature("android.hardware.type.television") ||
        context.packageManager.hasSystemFeature("android.software.leanback")
}

internal fun useTvDisplay(mode: TvDisplayMode, reportedAsTv: Boolean): Boolean = when (mode) {
    TvDisplayMode.AUTO -> reportedAsTv
    TvDisplayMode.TV -> true
    TvDisplayMode.HANDHELD -> false
}

private val tvModeBg = Color(0xFF080F1D)
private val tvModePanel = Color(0xFF11223B)
private val tvModeBlue = Color(0xFF43B8FF)
private val tvModeDim = Color(0xFFB4C8E5)
private val tvCardShape = RoundedCornerShape(14.dp)

/** Highlight only on TV. Existing phone/tablet modifiers render exactly as before. */
@Composable
internal fun Modifier.pmTvFocus(shape: Shape = tvCardShape): Modifier {
    if (!LocalPmTvMode.current) return this
    var focused by remember { mutableStateOf(false) }
    return this.onFocusChanged { focused = it.isFocused }
        .border(if (focused) 3.dp else 0.dp, if (focused) tvModeBlue else Color.Transparent, shape)
}

@Composable
internal fun TvAction(
    label: String, onClick: () -> Unit, modifier: Modifier = Modifier,
    primary: Boolean = false, selected: Boolean = false
) {
    var focused by remember { mutableStateOf(false) }
    val shape = RoundedCornerShape(12.dp)
    Box(modifier.onFocusChanged { focused = it.isFocused }
        .clip(shape)
        .background(if (primary || selected) Color(0xFF1C659B) else tvModePanel)
        .border(if (focused) 3.dp else 1.dp,
            if (focused) tvModeBlue else Color(0xFF304661), shape)
        .clickable(onClick = onClick)
        .heightIn(min = 52.dp).padding(horizontal = 18.dp, vertical = 12.dp),
        contentAlignment = Alignment.Center) {
        Text(label, color = Color.White, fontSize = 17.sp, fontWeight = FontWeight.SemiBold,
            maxLines = 1, overflow = TextOverflow.Ellipsis)
    }
}

private val tvDestinations = listOf(
    "Home", "Movies", "TV Shows", "Stremio", "Live TV", "Music",
    "Pictures", "Favourites", "Library", "Settings"
)

@Composable
internal fun TvHeader(tab: String, onNavigate: (String) -> Unit, onSearch: () -> Unit) {
    val homeFocus = remember { FocusRequester() }
    Row(Modifier.fillMaxWidth().background(Color(0xFF0C1525))
        .padding(start = 18.dp, end = 12.dp, top = 9.dp, bottom = 9.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Text("PersonalMedia", color = Color.White, fontWeight = FontWeight.Bold,
            fontSize = 21.sp, modifier = Modifier.padding(end = 8.dp))
        LazyRow(Modifier.weight(1f), horizontalArrangement = Arrangement.spacedBy(6.dp)) {
            items(tvDestinations) { destination ->
                TvAction(destination, { onNavigate(destination) },
                    modifier = if (destination == "Home") Modifier.focusRequester(homeFocus) else Modifier,
                    selected = destination == tab)
            }
        }
        TvAction("Search", onSearch)
    }
    LaunchedEffect(Unit) { homeFocus.requestFocus() }
}

/** Fixed-size, downsampled artwork: intended to run on 1 GB ARMv7 TV hardware. */
@Composable
private fun TvMediaCard(entry: MediaEntry, onClick: () -> Unit, landscape: Boolean = false) {
    val context = LocalContext.current
    val art = if (landscape) entry.backdrop.ifBlank { entry.art } else entry.art.ifBlank { entry.backdrop }
    val source = art.ifBlank { if (entry.type == "picture") entry.uri else "" }
    val width = if (landscape) 238.dp else 177.dp
    val height = if (landscape) 146.dp else 248.dp
    val image = remember(source, landscape) {
        if (source.isBlank()) null else ImageRequest.Builder(context).data(source)
            .size(if (landscape) 480 else 300, if (landscape) 300 else 430)
            .crossfade(false).build()
    }
    var focused by remember { mutableStateOf(false) }
    Box(Modifier.width(width).height(height).onFocusChanged { focused = it.isFocused }
        .clip(tvCardShape).background(tvModePanel)
        .border(if (focused) 3.dp else 1.dp,
            if (focused) tvModeBlue else Color(0xFF31435C), tvCardShape)
        .clickable(onClick = onClick)) {
        if (image != null) AsyncImage(model = image, contentDescription = entry.title,
            contentScale = ContentScale.Crop, modifier = Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().background(Brush.verticalGradient(
            listOf(Color(0x12070E1A), Color(0xEB050B15)))))
        Column(Modifier.align(Alignment.BottomStart).padding(12.dp),
            verticalArrangement = Arrangement.spacedBy(5.dp)) {
            Text(entry.title, color = Color.White, fontSize = 16.sp,
                fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis)
            Text(entry.type.uppercase(), color = tvModeDim, fontSize = 12.sp)
        }
    }
}

@Composable
private fun TvMediaRail(title: String, entries: List<MediaEntry>,
    onChoose: (MediaEntry) -> Unit, onViewAll: (() -> Unit)? = null) {
    if (entries.isEmpty()) return
    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text(title, color = Color.White, fontSize = 23.sp, fontWeight = FontWeight.Bold,
                modifier = Modifier.weight(1f))
            if (onViewAll != null) TvAction("View all", onViewAll)
        }
        LazyRow(horizontalArrangement = Arrangement.spacedBy(15.dp)) {
            items(entries.take(18), key = { it.uri }) { TvMediaCard(it, { onChoose(it) }, true) }
        }
    }
}

@Composable
private fun TvMediaDetails(entry: MediaEntry, onDismiss: () -> Unit,
    onPlay: (MediaEntry) -> Unit, onFavourite: (MediaEntry) -> Unit,
    onWatched: (MediaEntry) -> Unit) {
    val playFocus = remember(entry.uri) { FocusRequester() }
    Dialog(onDismissRequest = onDismiss) {
        Column(Modifier.fillMaxWidth().background(Color(0xFF102039), RoundedCornerShape(20.dp))
            .padding(25.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
            Text(entry.title, color = Color.White, fontWeight = FontWeight.Bold, fontSize = 28.sp,
                maxLines = 2, overflow = TextOverflow.Ellipsis)
            if (entry.plot.isNotBlank()) Text(entry.plot.take(320), color = tvModeDim,
                fontSize = 16.sp, maxLines = 4)
            Text(entry.folder.ifBlank { "Local media" }, color = tvModeDim, fontSize = 14.sp)
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                TvAction(if (entry.positionMs > 0L) "Resume" else "Play", {
                    onDismiss(); onPlay(entry)
                }, Modifier.focusRequester(playFocus), primary = true)
                TvAction(if (entry.favourite) "Unfavourite" else "Favourite", {
                    onFavourite(entry); onDismiss()
                })
            }
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                TvAction(if (entry.watched) "Mark unwatched" else "Mark watched", {
                    onWatched(entry); onDismiss()
                })
                TvAction("Back", onDismiss)
            }
        }
        LaunchedEffect(entry.uri) { playFocus.requestFocus() }
    }
}

/** TV-only local-media browsing; phone and tablet continue using their prior screens. */
@Composable
internal fun TvMediaScreen(tab: String, library: List<MediaEntry>,
    onPlay: (MediaEntry) -> Unit, onNavigate: (String) -> Unit,
    onFavourite: (MediaEntry) -> Unit, onWatched: (MediaEntry) -> Unit,
    onAddFolder: () -> Unit) {
    var detail by remember(tab) { mutableStateOf<MediaEntry?>(null) }
    var selectedShow by remember(tab) { mutableStateOf<TvShowGroup?>(null) }
    var selectedMovie by remember(tab) { mutableStateOf<MovieEditionGroup?>(null) }
    var selectedSeason by remember(tab) { mutableIntStateOf(1) }
    BackHandler(enabled = detail != null) { detail = null }
    BackHandler(enabled = selectedShow != null && detail == null) { selectedShow = null }
    BackHandler(enabled = selectedMovie != null && detail == null) { selectedMovie = null }
    val tvShows = remember(library) { LocalLibraryOrganizer.tvShows(library) }
    val movieGroups = remember(library) { LocalLibraryOrganizer.movieEditions(library) }
    val available = remember(tab, library) {
        when (tab) {
            "Movies" -> library.filter { it.type == "movie" }
            "TV Shows" -> library.filter { it.type == "tv" }
            "Music" -> library.filter { it.type == "music" }
            "Pictures" -> library.filter { it.type == "picture" }
            "Favourites" -> library.filter { it.favourite }
            else -> library
        }
    }
    Column(Modifier.fillMaxSize().background(tvModeBg)
        .padding(start = 32.dp, end = 26.dp, top = 16.dp),
        verticalArrangement = Arrangement.spacedBy(14.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("PERSONALMEDIA / TV", color = tvModeBlue, fontSize = 12.sp,
                    fontWeight = FontWeight.Bold, letterSpacing = 1.sp)
                Spacer(Modifier.height(4.dp))
                Text(if (selectedShow != null) selectedShow!!.title
                    else if (selectedMovie != null) selectedMovie!!.title
                    else if (tab == "Home") "Your media"
                    else if (tab == "Library") "Local library" else tab,
                    color = Color.White, fontSize = 30.sp, fontWeight = FontWeight.Bold)
            }
            if (selectedShow != null) TvAction("Back to shows", { selectedShow = null })
            else if (selectedMovie != null) TvAction("Back to movies", { selectedMovie = null })
            else TvAction("Add or scan folders", onAddFolder)
        }
        if (selectedMovie != null) {
            LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(bottom = 32.dp),
                verticalArrangement = Arrangement.spacedBy(11.dp)) {
                items(selectedMovie!!.editions, key = { it.uri }) { edition ->
                    TvAction(edition.title, { detail = edition }, modifier = Modifier.fillMaxWidth())
                }
            }
        } else if (selectedShow != null) {
            val episodes = selectedShow!!.episodes
            val seasons = remember(episodes) {
                episodes.map { LocalLibraryOrganizer.tvEpisode(it).season }.distinct().sorted()
            }
            LazyRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                items(seasons) { season ->
                    TvAction("Season $season", { selectedSeason = season },
                        selected = season == selectedSeason)
                }
            }
            LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(bottom = 32.dp),
                verticalArrangement = Arrangement.spacedBy(11.dp)) {
                items(episodes.filter { LocalLibraryOrganizer.tvEpisode(it).season == selectedSeason },
                    key = { it.uri }) { episode ->
                    val label = LocalLibraryOrganizer.tvEpisode(episode)
                    TvAction("${label.episode}. ${label.label}", { detail = episode },
                        modifier = Modifier.fillMaxWidth())
                }
            }
        } else if (tab == "Movies") {
            if (movieGroups.isEmpty()) Text("No movies found. Add or scan a folder.",
                color = tvModeDim, fontSize = 19.sp)
            else LazyVerticalGrid(GridCells.Adaptive(177.dp), Modifier.weight(1f),
                horizontalArrangement = Arrangement.spacedBy(17.dp),
                verticalArrangement = Arrangement.spacedBy(21.dp),
                contentPadding = PaddingValues(bottom = 30.dp)) {
                items(movieGroups, key = { it.key }) { movie ->
                    TvMediaCard(movie.editions.first().copy(title = movie.title), {
                        if (movie.editions.size == 1) detail = movie.editions.first()
                        else selectedMovie = movie
                    })
                }
            }
        } else if (tab == "TV Shows") {
            if (tvShows.isEmpty()) Text("No TV shows found. Add or scan a folder.",
                color = tvModeDim, fontSize = 19.sp)
            else LazyVerticalGrid(GridCells.Adaptive(177.dp), Modifier.weight(1f),
                horizontalArrangement = Arrangement.spacedBy(17.dp),
                verticalArrangement = Arrangement.spacedBy(21.dp),
                contentPadding = PaddingValues(bottom = 30.dp)) {
                items(tvShows, key = { it.key }) { show ->
                    TvMediaCard(show.episodes.first().copy(title = show.title), {
                        selectedShow = show
                        selectedSeason = show.episodes.firstOrNull()?.let { LocalLibraryOrganizer.tvEpisode(it).season } ?: 1
                    })
                }
            }
        } else if (tab == "Home" || tab == "Library") {
            val resume = remember(library) { library.filter { it.positionMs > 0L && !it.watched } }
            LazyColumn(Modifier.weight(1f), contentPadding = PaddingValues(bottom = 26.dp),
                verticalArrangement = Arrangement.spacedBy(26.dp)) {
                if (tab == "Home") item {
                    Row(horizontalArrangement = Arrangement.spacedBy(11.dp)) {
                        TvAction("Stremio", { onNavigate("Stremio") }, primary = true)
                        TvAction("Live TV", { onNavigate("Live TV") })
                        TvAction("All local media", { onNavigate("Library") })
                    }
                }
                item { TvMediaRail("Continue watching", resume, { detail = it }) }
                listOf(
                    Triple("Movies", "movie", "Movies"),
                    Triple("TV shows", "tv", "TV Shows"),
                    Triple("Music", "music", "Music"),
                    Triple("Pictures", "picture", "Pictures")
                ).forEach { (label, type, route) ->
                    item {
                        TvMediaRail(label, library.filter { it.type == type },
                            { detail = it }, { onNavigate(route) })
                    }
                }
                if (library.isEmpty()) item {
                    Text("No local media scanned yet. Add a media folder, or open Stremio or Live TV.",
                        color = tvModeDim, fontSize = 19.sp)
                }
            }
        } else if (available.isEmpty()) {
            Text("No ${tab.lowercase()} found in the local library. Add or scan a folder.",
                color = tvModeDim, fontSize = 19.sp)
        } else {
            LazyVerticalGrid(GridCells.Adaptive(177.dp), Modifier.weight(1f),
                horizontalArrangement = Arrangement.spacedBy(17.dp),
                verticalArrangement = Arrangement.spacedBy(21.dp),
                contentPadding = PaddingValues(bottom = 30.dp)) {
                items(available, key = { it.uri }) { TvMediaCard(it, { detail = it }) }
            }
        }
    }
    detail?.let { selected ->
        TvMediaDetails(selected, { detail = null }, onPlay, onFavourite, onWatched)
    }
}
