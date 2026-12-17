package com.example.disasterlink

import io.flutter.embedding.android.FlutterActivity

import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var mesh: MeshBle? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        mesh = MeshBle(this, engine.dartExecutor.binaryMessenger)
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        if (code == MeshBle.REQUEST) mesh?.afterPermission()
        else super.onRequestPermissionsResult(code, permissions, results)
    }

    override fun cleanUpFlutterEngine(engine: FlutterEngine) {
        mesh?.dispose()
        mesh = null
        super.cleanUpFlutterEngine(engine)
    }
}
