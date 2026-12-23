package app.m18bench

import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.BatteryFull
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.automirrored.outlined.ShowChart
import androidx.compose.material.icons.outlined.Timeline
import androidx.compose.material3.Button
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.io.BufferedReader
import java.io.InputStreamReader

private val Bg = Color(0xFF141212)
private val Surface = Color(0xFF1E1C1B)
private val Line = Color(0xFF383432)
private val TextMain = Color(0xFFECE8E2)
private val Muted = Color(0xFF9E9890)
private val Accent = Color(0xFFD7261E)
private val Pass = Color(0xFF6BB974)
private val Warn = Color(0xFFE8B046)
private val Fail = Color(0xFFD73832)

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val store = PackStore(this)
        setContent {
            MaterialTheme(colorScheme = darkColorScheme(primary = Accent, background = Bg, surface = Surface)) {
                BenchRoot(store)
            }
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun BenchRoot(store: PackStore) {
    var tab by remember { mutableIntStateOf(0) }
    var tick by remember { mutableIntStateOf(0) }
    fun refresh() { tick++ }
    Scaffold(
        containerColor = Bg,
        topBar = {
            TopAppBar(
                title = {
                    Column {
                        Text("M18 Bench", color = TextMain, fontWeight = FontWeight.SemiBold)
                        Text("Unofficial independent tool", color = Muted, fontSize = 12.sp)
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Bg),
            )
        },
        bottomBar = {
            NavigationBar(containerColor = Surface) {
                NavigationBarItem(selected = tab == 0, onClick = { tab = 0 }, icon = { Icon(Icons.Outlined.Timeline, null) }, label = { Text("Bench") })
                NavigationBarItem(selected = tab == 1, onClick = { tab = 1 }, icon = { Icon(Icons.Outlined.BatteryFull, null) }, label = { Text("Packs") })
                NavigationBarItem(selected = tab == 2, onClick = { tab = 2 }, icon = { Icon(Icons.AutoMirrored.Outlined.ShowChart, null) }, label = { Text("Logs") })
                NavigationBarItem(selected = tab == 3, onClick = { tab = 3 }, icon = { Icon(Icons.Outlined.Info, null) }, label = { Text("About") })
            }
        },
    ) { padding ->
        Box(Modifier.padding(padding).fillMaxSize().background(Bg)) {
            when (tab) {
                0 -> BenchScreen(store, tick) { id -> store.select(id); refresh() }
                1 -> PacksScreen(store, tick, ::refresh)
                2 -> LogsScreen(store, tick)
                else -> AboutScreen()
            }
        }
    }
}

@Composable
fun BenchScreen(store: PackStore, tick: Int, onSelect: (String) -> Unit) {
    val pack = store.selected
    val reading = pack?.latest
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("Sample packs are on this phone until you add your own readings. Live USB-C reads stay on the desktop bench.", color = Muted, fontSize = 13.sp)
        store.packs.forEach { item ->
            val selected = item.id == pack?.id
            Text(
                item.name,
                color = TextMain,
                modifier = Modifier
                    .border(1.dp, if (selected) Accent else Line, RoundedCornerShape(20.dp))
                    .background(if (selected) Accent.copy(alpha = 0.18f) else Surface, RoundedCornerShape(20.dp))
                    .clickable { onSelect(item.id) }
                    .padding(horizontal = 12.dp, vertical = 8.dp),
            )
        }
        if (pack != null && reading != null) {
            CardBlock {
                Text("BENCH READING", color = Muted, fontSize = 12.sp, letterSpacing = 1.2.sp)
                Text(reading.verdict.label(), color = verdictColor(reading.verdict), fontSize = 32.sp, fontWeight = FontWeight.SemiBold)
                Text("Thresholds for the bench, not a warranty test.", color = Muted, fontSize = 13.sp)
                reading.reasons.forEach { Text(it, color = TextMain, fontSize = 14.sp) }
                if (reading.demo) Text("Sample pack. These numbers are not from a live battery.", color = Accent, fontSize = 13.sp)
            }
            CardBlock {
                Text("IDENTITY", color = Muted, fontSize = 12.sp)
                Text(pack.name, color = TextMain, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                Metric("Profile", pack.profile.label())
                Metric("Chemistry", pack.chemistry.label())
                Metric("Cells", "${pack.cellCount}S")
                Metric("Type", pack.typeName)
                Metric("E-serial", pack.eSerial?.toString() ?: "—")
            }
            CardBlock { CellBalance(reading.cellsMv, pack.chemistry) }
            CardBlock {
                Text("PACK", color = Muted, fontSize = 12.sp)
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(reading.packV?.let { "%.2f V".format(it) } ?: "—", color = TextMain, fontSize = 32.sp, fontFamily = FontFamily.Monospace)
                    Text(reading.imbalanceMv?.let { "$it mV" } ?: "—", color = TextMain, fontFamily = FontFamily.Monospace)
                }
                Metric("Temperature", reading.temperatureC?.let { "%.1f °C".format(it) } ?: "—")
                Metric("Cycles", reading.cycles?.let { "%.1f".format(it) } ?: "—")
                Metric("Charge state", reading.chargeState.label())
                Metric("Sag", reading.sagMv?.let { "$it mV" } ?: "—")
                Metric("IR estimate", reading.internalResistanceMohm?.let { "%.1f mΩ".format(it) } ?: "—")
            }
        }
        Spacer(Modifier.height(tick.dp * 0))
    }
}

@Composable
fun PacksScreen(store: PackStore, tick: Int, refresh: () -> Unit) {
    val context = LocalContext.current
    var name by remember { mutableStateOf("") }
    var cells by remember { mutableStateOf("4100 4100 4100 4100 4100") }
    var message by remember { mutableStateOf<String?>(null) }
    val importer = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri: Uri? ->
        if (uri == null) return@rememberLauncherForActivityResult
        val text = context.contentResolver.openInputStream(uri)?.use { input ->
            BufferedReader(InputStreamReader(input)).readText()
        }.orEmpty()
        message = runCatching { "Imported ${store.importText(text)} packs." }.getOrElse { it.message }
        refresh()
    }
    val exporter = rememberLauncherForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { uri: Uri? ->
        if (uri == null) return@rememberLauncherForActivityResult
        context.contentResolver.openOutputStream(uri)?.use { it.write(LogCodec.exportJson(store.packs).toByteArray()) }
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        Text("Name a pack, keep its history on this device, and import or export JSON/CSV logs from the desktop bench.", color = Muted, fontSize = 13.sp)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            Button(onClick = { importer.launch("*/*") }) { Text("Import") }
            Button(onClick = { exporter.launch("m18-logs.json") }) { Text("Export JSON") }
        }
        store.packs.forEach { pack ->
            CardBlock {
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                    Text(pack.name, color = TextMain, fontWeight = FontWeight.SemiBold)
                    pack.latest?.let { Text(it.verdict.label(), color = verdictColor(it.verdict)) }
                }
                Text("${pack.chemistry.label()} · ${pack.cellCount}S · ${pack.readings.size} reads", color = Muted, fontSize = 13.sp)
                Row {
                    TextButton(onClick = { store.select(pack.id); refresh() }) { Text("Open") }
                    TextButton(onClick = { store.delete(pack.id); refresh() }) { Text("Delete") }
                }
            }
        }
        CardBlock {
            Text("ADD PACK", color = Muted, fontSize = 12.sp)
            OutlinedTextField(value = name, onValueChange = { name = it }, label = { Text("Name") }, modifier = Modifier.fillMaxWidth())
            OutlinedTextField(value = cells, onValueChange = { cells = it }, label = { Text("Cell mV") }, modifier = Modifier.fillMaxWidth())
            Button(onClick = {
                message = runCatching {
                    store.addManual(name, PackChemistry.liIon, PackProfile.m18, 5, 5.0, cells.split(" ").mapNotNull { it.toIntOrNull() }, 24.0, 0.0, 40, ChargeState.idle, null)
                    name = ""
                    refresh()
                    "Saved."
                }.getOrElse { it.message }
            }) { Text("Save pack") }
            message?.let { Text(it, color = Muted) }
        }
        if (store.packs.isEmpty()) Button(onClick = { store.seedSamples(); refresh() }) { Text("Restore sample packs") }
        Spacer(Modifier.height((tick * 0).dp))
    }
}

@Composable
fun LogsScreen(store: PackStore, tick: Int) {
    val pack = store.selected
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        if (pack == null) {
            Text("Select a pack to see its health history and bench logs.", color = Muted)
        } else {
            CardBlock {
                Text("HEALTH HISTORY", color = Muted, fontSize = 12.sp)
                Text(pack.name, color = TextMain, fontSize = 20.sp, fontWeight = FontWeight.SemiBold)
                pack.readings.forEach { reading ->
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                        Column {
                            Text(reading.verdict.label(), color = verdictColor(reading.verdict))
                            Text(reading.atLabel, color = Muted, fontSize = 12.sp)
                        }
                        Text(reading.packV?.let { "%.2f V".format(it) } ?: "—", color = TextMain, fontFamily = FontFamily.Monospace)
                    }
                }
            }
            CardBlock {
                Text("DISCHARGE / CHARGE BENCH", color = Muted, fontSize = 12.sp)
                val log = pack.benchLogs.firstOrNull()
                if (log == null) {
                    Text("No bench log on this pack yet.", color = Muted)
                } else {
                    Text("${log.kind} · ${log.title}", color = TextMain)
                    BenchChart(log)
                    log.samples.forEach { sample ->
                        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
                            Text("%.0fs".format(sample.tSec), color = Muted, fontFamily = FontFamily.Monospace)
                            Text("%.2f V".format(sample.packV), color = TextMain, fontFamily = FontFamily.Monospace)
                            Text("%.1f A".format(sample.currentA), color = Muted, fontFamily = FontFamily.Monospace)
                        }
                    }
                }
            }
        }
        Spacer(Modifier.height((tick * 0).dp))
    }
}

@Composable
fun AboutScreen() {
    val context = LocalContext.current
    fun open(url: String) {
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
    }
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        CardBlock {
            Text("M18 Bench", color = TextMain, fontSize = 28.sp, fontWeight = FontWeight.SemiBold)
            Text("Version 1.0.0 (1)", color = Muted)
            Text("Native battery bench for M18 18V / 5S packs and other rechargeable packs: Li-Ion, LiFePO4, and NiMH, including 3S, 4S, 5S, 6S, 10S, and custom cell counts.", color = TextMain)
        }
        CardBlock {
            Text("UNOFFICIAL / INDEPENDENT TOOL", color = Accent, fontSize = 12.sp, letterSpacing = 1.2.sp)
            Text("This app is unofficial. It is not affiliated with, endorsed by, or sponsored by Milwaukee Electric Tool or any battery manufacturer. Names of battery platforms are used only to describe pack types.", color = TextMain)
            Text("Pack inventory, health scores, and logs stay on this device.", color = Muted, fontSize = 13.sp)
        }
        CardBlock {
            Text("Privacy Policy", color = Accent, modifier = Modifier.clickable { open("https://linespotting.com/privacy-policy/") }.padding(vertical = 6.dp))
            Text("Apple Standard EULA", color = Accent, modifier = Modifier.clickable { open("https://www.apple.com/legal/internet-services/itunes/dev/stdeula/") }.padding(vertical = 6.dp))
        }
    }
}

@Composable
fun CardBlock(content: @Composable () -> Unit) {
    Column(
        Modifier.fillMaxWidth().background(Surface, RoundedCornerShape(12.dp)).border(1.dp, Line, RoundedCornerShape(12.dp)).padding(16.dp),
        verticalArrangement = Arrangement.spacedBy(6.dp),
        content = { content() },
    )
}

@Composable
fun Metric(label: String, value: String) {
    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
        Text(label, color = Muted)
        Text(value, color = TextMain, fontFamily = FontFamily.Monospace)
    }
}

@Composable
fun CellBalance(cells: List<Int>, chemistry: PackChemistry) {
    Text("CELL BALANCE", color = Muted, fontSize = 12.sp)
    val min = cells.minOrNull()
    val max = cells.maxOrNull()
    if (min != null && max != null) Text("Δ ${max - min} mV", color = TextMain, fontFamily = FontFamily.Monospace)
    cells.forEachIndexed { index, mv ->
        Row(verticalAlignment = Alignment.CenterVertically) {
            Text("C${index + 1}", color = Muted, modifier = Modifier.width(28.dp), fontFamily = FontFamily.Monospace, fontSize = 12.sp)
            val span = (chemistry.cellFullMv() - chemistry.cellEmptyMv()).coerceAtLeast(1)
            val frac = ((mv - chemistry.cellEmptyMv()).coerceIn(0, span)).toFloat() / span
            Box(Modifier.weight(1f).height(12.dp).background(Line, RoundedCornerShape(8.dp))) {
                Box(Modifier.fillMaxWidth(frac).height(12.dp).background(if (mv < chemistry.cellFloorMv()) Fail else TextMain, RoundedCornerShape(8.dp)))
            }
            Text("$mv", color = TextMain, modifier = Modifier.width(48.dp), fontFamily = FontFamily.Monospace, fontSize = 12.sp)
        }
    }
}

@Composable
fun BenchChart(log: BenchLog) {
    val volts = log.samples.map { it.packV }
    val minV = volts.minOrNull() ?: 0.0
    val maxV = (volts.maxOrNull() ?: 1.0).coerceAtLeast(minV + 0.1)
    Canvas(Modifier.fillMaxWidth().height(120.dp).padding(vertical = 8.dp)) {
        if (log.samples.size < 2) return@Canvas
        val path = Path()
        log.samples.forEachIndexed { index, sample ->
            val x = size.width * index / (log.samples.size - 1).coerceAtLeast(1)
            val y = size.height * (1f - ((sample.packV - minV) / (maxV - minV)).toFloat())
            if (index == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        drawPath(path, Accent, style = Stroke(width = 4f, cap = StrokeCap.Round))
        drawLine(Line, Offset(0f, size.height), Offset(size.width, size.height))
    }
}

fun verdictColor(verdict: BenchVerdict) = when (verdict) {
    BenchVerdict.pass -> Pass
    BenchVerdict.warn -> Warn
    BenchVerdict.fail -> Fail
}
