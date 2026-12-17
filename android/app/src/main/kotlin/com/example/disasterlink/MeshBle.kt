package com.example.disasterlink

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.*
import android.bluetooth.le.*
import android.content.pm.PackageManager
import android.os.*
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

// Single GATT operation at a time. All state transitions run on the main loop.
@SuppressLint("MissingPermission")
@Suppress("DEPRECATION")
class MeshBle(private val activity: Activity, messenger: BinaryMessenger) {
    companion object {
        const val REQUEST = 28190
        private val service = UUID.fromString("6ba1b218-15a8-461f-9fa8-5dcae273eafd")
        private val toRadio = UUID.fromString("f75c76d2-129e-4dad-a1dd-7866124401e7")
        private val fromRadio = UUID.fromString("2c55e69e-4993-11ed-b878-0242ac120002")
        private val fromNum = UUID.fromString("ed9da18c-a800-4f66-a670-aa7547e34453")
        private val cccd = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
    }

    private val handler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "disasterlink/mesh")
    private val adapter get() = activity.getSystemService(BluetoothManager::class.java)?.adapter
    private val required = if (Build.VERSION.SDK_INT >= 31)
        arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
    else arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION, Manifest.permission.ACCESS_FINE_LOCATION)
    private val candidates = linkedMapOf<String, BluetoothDevice>()
    private var scanner: BluetoothLeScanner? = null
    private var scan: ScanCallback? = null
    private var scanResult: MethodChannel.Result? = null
    private var gatt: BluetoothGatt? = null
    private var pending: MethodChannel.Result? = null
    private var draining = false
    private var notifications = 0
    private var readingAt = 0
    private var mtu = 23

    private fun allowed() = required.all { activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED }

    fun afterPermission() {
        if (scanResult == null) return
        if (!allowed()) return stopScan("permission")
        try {
            val current = adapter?.bluetoothLeScanner ?: return stopScan("disabled")
            scanner = current
            val listener = object : ScanCallback() {
                override fun onScanResult(type: Int, result: ScanResult) {
                    if (scan === this && allowed()) candidates[result.device.address] = result.device
                }
                override fun onScanFailed(errorCode: Int) {
                    if (scan === this) stopScan("unavailable")
                }
            }
            scan = listener
            val filter = ScanFilter.Builder().setServiceUuid(ParcelUuid(service)).build()
            current.startScan(listOf(filter), ScanSettings.Builder().build(), listener)
            handler.postDelayed({ if (scan === listener) stopScan(null) }, 6000)
        } catch (_: RuntimeException) { stopScan("unavailable") }
    }

    private fun stopScan(error: String?) {
        val listener = scan
        scan = null
        if (listener != null) runCatching { scanner?.stopScan(listener) }
        scanner = null
        val result = scanResult
        scanResult = null
        if (error == null) result?.success(candidates.keys.toList())
        else result?.error(error, null, null)
    }

    private fun complete(value: Any?) {
        val result = pending
        pending = null
        result?.success(value)
    }

    private fun close(error: String) {
        val old = gatt
        gatt = null
        draining = false
        runCatching { old?.close() }
        val result = pending
        pending = null
        result?.error(error, null, null)
    }

    private fun update(link: BluetoothGatt, status: Int, action: () -> Unit) {
        handler.post {
            if (link === gatt) {
                if (status != BluetoothGatt.GATT_SUCCESS) close("disconnected")
                else try { action() } catch (_: RuntimeException) { close("unavailable") }
            }
        }
    }

    private val callback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(g: BluetoothGatt, status: Int, state: Int) =
            update(g, status) {
                if (state == BluetoothProfile.STATE_DISCONNECTED) close("disconnected")
                else if (state == BluetoothProfile.STATE_CONNECTED && !g.requestMtu(512)) close("unsupported")
            }

        override fun onMtuChanged(g: BluetoothGatt, size: Int, status: Int) =
            update(g, status) {
                mtu = size
                if (size < 512 || !g.discoverServices()) close("unsupported")
            }

        override fun onServicesDiscovered(g: BluetoothGatt, status: Int) =
            update(g, status) {
                val mesh = g.getService(service) ?: return@update close("unsupported")
                val notify = mesh.getCharacteristic(fromNum) ?: return@update close("unsupported")
                val desc = notify.getDescriptor(cccd) ?: return@update close("unsupported")
                val read = mesh.getCharacteristic(fromRadio) ?: return@update close("unsupported")
                val write = mesh.getCharacteristic(toRadio) ?: return@update close("unsupported")
                if ((read.properties and BluetoothGattCharacteristic.PROPERTY_READ) == 0 ||
                    (write.properties and BluetoothGattCharacteristic.PROPERTY_WRITE) == 0 ||
                    !g.setCharacteristicNotification(notify, true)) return@update close("unsupported")
                desc.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                if (!g.writeDescriptor(desc)) close("unsupported")
            }

        override fun onDescriptorWrite(g: BluetoothGatt, desc: BluetoothGattDescriptor, status: Int) =
            update(g, status) { complete(null) }

        override fun onCharacteristicWrite(g: BluetoothGatt, c: BluetoothGattCharacteristic, status: Int) =
            update(g, status) { draining = true; complete(null) }

        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic) =
            update(g, 0) { if (c.uuid == fromNum) { notifications++; draining = true } }

        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray) =
            onCharacteristicChanged(g, c)

        override fun onCharacteristicRead(g: BluetoothGatt, c: BluetoothGattCharacteristic, status: Int) =
            onCharacteristicRead(g, c, c.value ?: byteArrayOf(), status)

        override fun onCharacteristicRead(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray, status: Int) {
            val bytes = value.clone()
            update(g, status) {
                draining = bytes.isNotEmpty() || notifications != readingAt
                complete(bytes)
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        handler.removeCallbacksAndMessages(null)
        stopScan("disconnected")
        close("disconnected")
        candidates.clear()
    }
    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "close") {
                stopScan("disconnected")
                close("disconnected")
                result.success(null)
            } else if (pending != null || scanResult != null) {
                result.error("unavailable", null, null)
            } else if (call.method == "discover") {
                scanResult = result
                candidates.clear()
                try {
                    if (adapter == null) stopScan("unsupported")
                    else if (!allowed()) activity.requestPermissions(required, REQUEST)
                    else afterPermission()
                } catch (_: RuntimeException) { stopScan("permission") }
            } else if (!allowed()) {
                result.error("permission", null, null)
            } else {
                pending = result
                try {
                    when (call.method) {
                        "open" -> {
                            val device = candidates[call.arguments as? String ?: ""]
                            if (device == null || gatt != null) close("unsupported")
                            else {
                                gatt = device.connectGatt(activity, false, callback, BluetoothDevice.TRANSPORT_LE)
                                if (gatt == null) close("unavailable")
                            }
                        }
                        "read" -> {
                            val link = gatt
                            if (link == null) close("disconnected")
                            else if (!draining) complete(byteArrayOf())
                            else {
                                readingAt = notifications
                                if (!link.readCharacteristic(link.getService(service).getCharacteristic(fromRadio)))
                                    close("disconnected")
                            }
                        }
                        "write" -> {
                            val bytes = call.arguments as? ByteArray
                            val link = gatt
                            if (link == null || bytes == null || bytes.size > minOf(512, mtu - 3)) close("unsupported")
                            else {
                                val target = link.getService(service).getCharacteristic(toRadio)
                                target.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
                                target.value = bytes
                                if (!link.writeCharacteristic(target)) close("disconnected")
                            }
                        }
                        else -> close("unsupported")
                    }
                } catch (_: RuntimeException) { close("unavailable") }
            }
        }
    }

}
