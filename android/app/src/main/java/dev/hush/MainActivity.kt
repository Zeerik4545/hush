package dev.hush

import android.Manifest
import android.bluetooth.BluetoothDevice
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.lifecycle.compose.collectAsStateWithLifecycle

class MainActivity : ComponentActivity() {
    private val vm: Earbuds by viewModels()
    private val prefs by lazy { getSharedPreferences("hush", MODE_PRIVATE) }
    private var themeId by mutableStateOf(ThemeID.Clean)
    private var popup by mutableStateOf(true)

    private val permission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { vm.connect() }

    private val aclReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                BluetoothDevice.ACTION_ACL_CONNECTED -> vm.onAclConnected()
                BluetoothDevice.ACTION_ACL_DISCONNECTED -> vm.onAclDisconnected()
            }
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        themeId = runCatching { ThemeID.valueOf(prefs.getString("theme", "Clean")!!) }.getOrDefault(ThemeID.Clean)
        popup = prefs.getBoolean("popup", true)
        vm.hasPermission = {
            ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
        }
        val demo = intent.getBooleanExtra("demo", false)
        if (demo) intent.getStringExtra("theme")?.let { n -> ThemeID.entries.firstOrNull { it.name == n }?.let { themeId = it } }
        val demoTab = intent.getStringExtra("tab")?.let { n -> Tab.entries.firstOrNull { it.name == n } } ?: Tab.Sound

        setContent {
            val dark = themeId == ThemeID.Clean && isSystemInDarkTheme()
            LaunchedEffect(dark) {
                val style = if (dark) SystemBarStyle.dark(0) else SystemBarStyle.light(0, 0)
                enableEdgeToEdge(statusBarStyle = style, navigationBarStyle = style)
            }
            val theme = Theme(themeId, dark)
            val ui = UiPrefs(
                theme = themeId, setTheme = { themeId = it; prefs.edit().putString("theme", it.name).apply() },
                popup = popup, setPopup = { popup = it; prefs.edit().putBoolean("popup", it).apply() },
                requestPermission = { permission.launch(Manifest.permission.BLUETOOTH_CONNECT) },
            )
            MaterialTheme(colorScheme = if (dark) darkColorScheme() else lightColorScheme()) {
                CompositionLocalProvider(LocalTheme provides theme) {
                    if (demo) {
                        HushScreen(Status.Connected, Demo.state, true, "R60i NC", 1, null, ui, demoTab)
                    } else {
                        val status by vm.status.collectAsStateWithLifecycle()
                        val state by vm.state.collectAsStateWithLifecycle()
                        val hasState by vm.hasState.collectAsStateWithLifecycle()
                        val name by vm.name.collectAsStateWithLifecycle()
                        val count by vm.connectionCount.collectAsStateWithLifecycle()
                        HushScreen(status, state, hasState, name, count, vm, ui)
                    }
                }
            }
        }

        if (!demo) {
            if (vm.hasPermission()) vm.connect() else permission.launch(Manifest.permission.BLUETOOTH_CONNECT)
        }
    }

    override fun onStart() {
        super.onStart()
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_ACL_CONNECTED)
            addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED)
        }
        ContextCompat.registerReceiver(this, aclReceiver, filter, ContextCompat.RECEIVER_EXPORTED)
        if (vm.hasPermission()) vm.connect()
    }

    override fun onStop() {
        super.onStop()
        unregisterReceiver(aclReceiver)
    }
}

/** Sample state for UI previews on devices without the earbuds (launch with --ez demo true). */
object Demo {
    private val bytes = intArrayOf(1, 1, 7, 6, 1, 0, 48, 49, 46, 56, 51, 48, 49, 46, 56, 51, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48,
        48, 48, 48, 48, 48, 48, 48, 49, 46, 56, 51, 4, 0xfe, 0xfe, 100, 100, 110, 120, 130, 130, 120, 110, 120, 0, 255, 255,
        255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120,
        120, 120, 120, 120, 120, 120, 0, 0, 0, 0, 2, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120, 120,
        120, 120, 120, 120, 120, 0, 0, 10, 0xff, 0xff, 0x63, 0x66, 0xff, 0xff, 0x44, 0x44, 51, 0, 0x30, 0, 0, 1, 0, 0, 0, 50,
        1, 1, 0, 1, 1, 2, 1, 85, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 255, 255, 255, 255)
    val state = DeviceState.parse(bytes.toList())!!
}
