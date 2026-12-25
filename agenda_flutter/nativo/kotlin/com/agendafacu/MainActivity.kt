package com.agendafacu

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        if (Build.VERSION.SDK_INT >= 33)
            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 1)
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "agenda").setMethodCallHandler { call, res ->
            val p = Datos.prefs(this)
            when (call.method) {
                "leer" -> { Datos.guardar(this, Datos.eventos(this)); res.success(p.all) }
                "poner" -> {
                    val k = call.argument<String>("k")!!
                    when (val v = call.argument<Any>("v")) {
                        is Boolean -> p.edit().putBoolean(k, v).apply()
                        is Int -> p.edit().putInt(k, v).apply()
                        is String -> p.edit().putString(k, v).apply()
                    }
                    res.success(null)
                }
                // Cancela los avisos, guarda la lista y los vuelve a programar
                "eventos" -> {
                    Datos.eventos(this).forEach { Aviso.cancelar(this, it) }
                    p.edit().putString("eventos", call.arguments as String).apply()
                    res.success(Datos.eventos(this).filter { !Aviso.programar(this, it) }.map { it.id })
                }
                "probar" -> { Aviso().mostrar(this, 0, "Aviso de prueba", System.currentTimeMillis()); res.success(null) }
                else -> res.notImplemented()
            }
        }
    }
}
