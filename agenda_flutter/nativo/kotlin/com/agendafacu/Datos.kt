package com.agendafacu

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

data class Evento(val id: Int, val titulo: String, var cuando: Long, val semanal: Boolean,
                  val aula: String = "", val duracion: Int = 60)

object Datos {
    fun prefs(c: Context) = c.getSharedPreferences("agenda", Context.MODE_PRIVATE)

    fun eventos(c: Context): MutableList<Evento> {
        val a = JSONArray(prefs(c).getString("eventos", "[]"))
        val lista = MutableList(a.length()) {
            val o = a.getJSONObject(it)
            Evento(o.getInt("id"), o.getString("titulo"), o.getLong("cuando"), o.getBoolean("semanal"),
                o.optString("aula"), o.optInt("duracion", 60))
        }
        // Las clases semanales pasan a la semana siguiente
        lista.filter { it.semanal }.forEach {
            val cal = Calendar.getInstance().apply { timeInMillis = it.cuando }
            while (cal.timeInMillis < System.currentTimeMillis()) cal.add(Calendar.WEEK_OF_YEAR, 1)
            it.cuando = cal.timeInMillis
        }
        // Lo que no se repite desaparece cuando termina
        lista.removeAll { !it.semanal && it.cuando + it.duracion * 60_000L < System.currentTimeMillis() }
        lista.sortBy { it.cuando }
        return lista
    }

    fun guardar(c: Context, lista: List<Evento>) {
        val a = JSONArray()
        lista.forEach {
            a.put(JSONObject().put("id", it.id).put("titulo", it.titulo)
                .put("cuando", it.cuando).put("semanal", it.semanal)
                .put("aula", it.aula).put("duracion", it.duracion))
        }
        prefs(c).edit().putString("eventos", a.toString()).apply()
    }
}
