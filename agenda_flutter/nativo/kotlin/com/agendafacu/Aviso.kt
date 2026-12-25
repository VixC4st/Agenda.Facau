package com.agendafacu

import android.app.*
import android.content.*
import android.media.AudioAttributes
import android.net.Uri
import java.text.DateFormat
import java.util.Date

class Aviso : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val titulo = i.getStringExtra("titulo")
        if (titulo != null) mostrar(c, i.getIntExtra("id", 0), titulo, i.getLongExtra("cuando", 0))
        // Reprograma (tras reiniciar el teléfono o para la semana siguiente)
        Datos.eventos(c).forEach { programar(c, it) }
    }

    fun mostrar(c: Context, id: Int, titulo: String, cuando: Long) {
        val p = Datos.prefs(c)
        val sonido = p.getBoolean("sonido", true)
        val vibrar = p.getBoolean("vibrar", true)
        val agudo = p.getBoolean("agudo", true)
        // Android no permite cambiar un canal ya creado: se usa uno por combinación
        val canal = "av_${sonido}_${vibrar}_$agudo"
        val nm = c.getSystemService(NotificationManager::class.java)
        val ch = NotificationChannel(canal,
            "Avisos (${if (!sonido) "sin sonido" else if (agudo) "agudo" else "grave"}" +
                "${if (vibrar) ", vibra" else ""})", NotificationManager.IMPORTANCE_HIGH)
        val res = if (agudo) R.raw.agudo else R.raw.grave
        ch.setSound(if (sonido) Uri.parse("android.resource://${c.packageName}/$res") else null,
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build())
        ch.enableVibration(vibrar)
        nm.createNotificationChannel(ch)
        val abrir = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE)
        nm.notify(id, Notification.Builder(c, canal)
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(titulo)
            .setContentText(DateFormat.getDateTimeInstance(DateFormat.MEDIUM, DateFormat.SHORT)
                .format(Date(cuando)))
            .setContentIntent(abrir).setAutoCancel(true).build())
    }

    companion object {
        private fun pendiente(c: Context, e: Evento) = PendingIntent.getBroadcast(c, e.id,
            Intent(c, Aviso::class.java).putExtra("id", e.id).putExtra("titulo", e.titulo)
                .putExtra("cuando", e.cuando),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

        fun cancelar(c: Context, e: Evento) =
            c.getSystemService(AlarmManager::class.java).cancel(pendiente(c, e))

        fun programar(c: Context, e: Evento): Boolean {
            val antes = Datos.prefs(c).getInt("antes", 15) * 60_000L
            var momento = e.cuando - antes
            val ahora = System.currentTimeMillis()
            // Si el aviso de esta semana ya pasó, se programa el próximo
            if (momento <= ahora && e.semanal) momento += 7 * 24 * 60 * 60_000L
            if (momento <= ahora) return false
            val hora = if (momento > e.cuando - antes) e.cuando + 7 * 24 * 60 * 60_000L else e.cuando
            val am = c.getSystemService(AlarmManager::class.java)
            val pi = pendiente(c, e.copy(cuando = hora))
            try {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, momento, pi)
            } catch (x: SecurityException) {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, momento, pi)
            }
            return true
        }
    }
}
