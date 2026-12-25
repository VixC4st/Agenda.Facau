import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const canal = MethodChannel('agenda');
const dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
const tiempos = {15: '15 minutos', 60: '1 hora', 1440: '1 día'};
String dos(int n) => n.toString().padLeft(2, '0');
String hm(DateTime d) => '${dos(d.hour)}:${dos(d.minute)}';
DateTime cuando(Map e) => DateTime.fromMillisecondsSinceEpoch(e['cuando']);
String detalle(Map e) =>
    '${e['titulo']}\nAula: ${(e['aula'] ?? '') == '' ? '-' : e['aula']}\n'
    'Horario: ${hm(cuando(e))} - ${hm(cuando(e).add(Duration(minutes: e['duracion'])))}';

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const Inicio(),
    ));

class Inicio extends StatefulWidget {
  const Inicio({super.key});
  @override
  State<Inicio> createState() => _Inicio();
}

class _Inicio extends State<Inicio> with WidgetsBindingObserver {
  String pantalla = 'lista';
  Map datos = {};
  List<Map> eventos = [];
  final abiertos = <String>{};
  bool barra = true;
  final colores = {
    'fondo': const HSVColor.fromAHSV(1, 220, .2, .12),
    'boton': const HSVColor.fromAHSV(1, 210, .7, .85),
  };
  static final base = Map<String, HSVColor>.unmodifiable({
    'fondo': const HSVColor.fromAHSV(1, 220, .2, .12),
    'boton': const HSVColor.fromAHSV(1, 210, .7, .85),
  });

  Color get fondo => colores['fondo']!.toColor();
  Color get boton => colores['boton']!.toColor();
  Color sobre(Color c) => c.computeLuminance() > .18 ? Colors.black : Colors.white;
  Color get tinta => sobre(fondo);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    leer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) leer();
  }

  Future<void> leer() async {
    final d = await canal.invokeMapMethod('leer') ?? {};
    setState(() {
      datos = d;
      eventos = (jsonDecode(d['eventos'] ?? '[]') as List).cast<Map>();
      for (final k in colores.keys.toList()) {
        final s = d[k] as String?;
        if (s != null) {
          final v = s.split(',').map(double.parse).toList();
          colores[k] = HSVColor.fromAHSV(1, v[0], v[1], v[2]);
        }
      }
    });
  }

  Future<void> poner(String k, Object v) async {
    setState(() => datos = {...datos, k: v});
    await canal.invokeMethod('poner', {'k': k, 'v': v});
  }

  void color(String k, HSVColor c) {
    setState(() => colores[k] = c);
    poner(k, '${c.hue},${c.saturation},${c.value}');
  }

  Future<List> guardar(List<Map> lista) async {
    final sin = await canal.invokeListMethod('eventos', jsonEncode(lista)) ?? [];
    await leer();
    return sin;
  }

  void aviso(String t) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));

  Widget texto(String t, [double tam = 17]) =>
      Text(t, style: TextStyle(color: tinta, fontSize: tam, height: 1.25));

  Widget btn(String t, VoidCallback f, {IconData? icono, double alto = 43}) => SizedBox(
        width: double.infinity,
        height: alto,
        child: FilledButton(
          onPressed: f,
          style: FilledButton.styleFrom(
              backgroundColor: boton,
              foregroundColor: sobre(boton),
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
          child: icono == null
              ? Text(t, style: const TextStyle(fontSize: 17))
              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icono, size: 26),
                  Text(t, style: const TextStyle(fontSize: 15)),
                ]),
        ),
      );

  List<Widget> lista() => [
        texto('Agenda de la facu', 24),
        const SizedBox(height: 22),
        if (eventos.isEmpty) texto('Todavía no cargaste nada.'),
        for (final e in eventos) ...[
          // Tocar el texto abre la edición, sin sumar botones al diseño
          InkWell(
            onTap: () => editar(e),
            child: SizedBox(
              width: double.infinity,
              child: texto('${detalle(e)}\n${dias[cuando(e).weekday - 1]}'
                  '${e['semanal'] ? ' · cada semana' : ' ${cuando(e).day}/${cuando(e).month}'}'),
            ),
          ),
          const SizedBox(height: 6),
          btn('Borrar', () => borrar(e)),
          const SizedBox(height: 24),
        ],
      ];

  Future<void> borrar(Map e) async {
    final si = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(content: Text('¿Borrar ${e['titulo']}?'), actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
            ]));
    if (si == true) await guardar(eventos.where((x) => x['id'] != e['id']).toList());
  }

  List<Widget> tabla() {
    final porDia = List.generate(7, (d) {
      final l = eventos.where((e) => cuando(e).weekday == d + 1).toList();
      l.sort((a, b) => hm(cuando(a)).compareTo(hm(cuando(b))));
      return l;
    });
    final filas = porDia.map((l) => l.length).fold(0, (a, b) => a > b ? a : b);
    Widget celda(String t) => Padding(padding: const EdgeInsets.all(10), child: texto(t, 16));
    return [
      texto('Horarios', 24),
      const SizedBox(height: 14),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const FixedColumnWidth(160),
          border: TableBorder.all(color: tinta),
          children: [
            TableRow(children: [for (final d in dias) celda(d)]),
            for (var n = 0; n < filas; n++)
              TableRow(children: [
                for (final l in porDia)
                  celda(n >= l.length
                      ? ''
                      : detalle(l[n]) +
                          (l[n]['semanal'] ? '' : '\nFecha: ${cuando(l[n]).day}/${cuando(l[n]).month}'))
              ]),
          ],
        ),
      ),
      const SizedBox(height: 6),
      texto('Deslizá hacia el costado para ver todos los días.', 15),
    ];
  }

  Widget opcion(String t, String k) {
    final v = datos[k] as bool? ?? true;
    return InkWell(
      onTap: () => poner(k, !v),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Flexible(child: texto(t, 19)),
          const SizedBox(width: 6),
          Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
                color: v ? const Color(0xFF99C8FF) : Colors.transparent,
                border: Border.all(color: const Color(0xFF99C8FF)),
                borderRadius: BorderRadius.circular(3)),
            child: v ? const Icon(Icons.check, size: 13, color: Colors.black87) : null,
          ),
        ]),
      ),
    );
  }

  List<Widget> selector(String titulo, String k) {
    final c = colores[k]!;
    Widget barrita(String n, double v, double max, HSVColor Function(double) f) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          texto(n),
          SliderTheme(
            data: SliderThemeData(
                trackHeight: 5,
                activeTrackColor: const Color(0xFF2F3236),
                inactiveTrackColor: const Color(0xFF2F3236),
                thumbShape: const Perilla(),
                overlayShape: SliderComponentShape.noOverlay),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Slider(value: v, max: max, onChanged: (x) => color(k, f(x))),
            ),
          ),
        ]);
    return [
      btn('$titulo ${abiertos.contains(k) ? '▲' : '▼'}',
          () => setState(() => abiertos.remove(k) ? null : abiertos.add(k))),
      const SizedBox(height: 10),
      if (abiertos.contains(k)) ...[
        barrita('Tono', c.hue, 360, c.withHue),
        barrita('Opaco a vivo', c.saturation, 1, c.withSaturation),
        barrita('Oscuro a brillante', c.value, 1, c.withValue),
        const SizedBox(height: 6),
      ],
    ];
  }

  List<Widget> ajustes() {
    final antes = datos['antes'] as int? ?? 15;
    return [
      btn('← Volver', () => setState(() => pantalla = 'lista')),
      const SizedBox(height: 16),
      texto('Avisos', 24),
      const SizedBox(height: 6),
      opcion('Sonido', 'sonido'),
      opcion('Vibración', 'vibrar'),
      opcion('Sonido agudo (apagado: grave)', 'agudo'),
      const SizedBox(height: 10),
      btn('Avisar ${tiempos[antes]} antes', () async {
        final t = await showDialog<int>(
            context: context,
            builder: (c) => SimpleDialog(children: [
                  for (final o in tiempos.entries)
                    SimpleDialogOption(
                        onPressed: () => Navigator.pop(c, o.key), child: Text(o.value))
                ]));
        if (t != null) {
          await poner('antes', t);
          await guardar(eventos);
        }
      }),
      const SizedBox(height: 10),
      btn('Probar aviso', () => canal.invokeMethod('probar')),
      const SizedBox(height: 10),
      ...selector('Color de fondo', 'fondo'),
      ...selector('Color de botones', 'boton'),
      btn('Restablecer colores', () {
        for (final e in base.entries) {
          color(e.key, e.value);
        }
      }),
    ];
  }

  Future<void> editar([Map? previo]) async {
    final nombre = TextEditingController(text: previo?['titulo']);
    final aula = TextEditingController(text: previo?['aula']);
    final ini = previo == null ? null : cuando(previo);
    var fecha = ini ?? DateTime.now();
    var desde = ini == null ? const TimeOfDay(hour: 8, minute: 0) : TimeOfDay.fromDateTime(ini);
    var hasta = ini == null
        ? const TimeOfDay(hour: 9, minute: 0)
        : TimeOfDay.fromDateTime(ini.add(Duration(minutes: previo!['duracion'])));
    bool semanal = previo?['semanal'] ?? false;
    String error = '';
    final nuevo = await showDialog<Map>(
      context: context,
      builder: (c) => StatefulBuilder(builder: (c, set) {
        Future<TimeOfDay?> hora(TimeOfDay t) => showTimePicker(context: c, initialTime: t);
        return AlertDialog(
          title: Text(previo == null ? 'Nuevo horario' : 'Editar horario'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: nombre, decoration: const InputDecoration(hintText: 'Materia o examen')),
              TextField(controller: aula, decoration: const InputDecoration(hintText: 'Aula')),
              TextButton(
                  onPressed: () async {
                    final f = await showDatePicker(
                        context: c,
                        initialDate: fecha,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100));
                    if (f != null) set(() => fecha = f);
                  },
                  child: Text('Fecha: ${fecha.day}/${fecha.month}/${fecha.year}')),
              TextButton(
                  onPressed: () async {
                    final t = await hora(desde);
                    if (t != null) set(() => desde = t);
                  },
                  child: Text('Inicio: ${desde.format(c)}')),
              TextButton(
                  onPressed: () async {
                    final t = await hora(hasta);
                    if (t != null) set(() => hasta = t);
                  },
                  child: Text('Fin: ${hasta.format(c)}')),
              CheckboxListTile(
                  title: const Text('Se repite cada semana'),
                  value: semanal,
                  onChanged: (v) => set(() => semanal = v!)),
              if (error != '') Text(error, style: const TextStyle(color: Colors.red)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
            TextButton(
                onPressed: () {
                  final a = DateTime(fecha.year, fecha.month, fecha.day, desde.hour, desde.minute);
                  final dur = (hasta.hour - desde.hour) * 60 + hasta.minute - desde.minute;
                  if (dur <= 0) {
                    set(() => error = 'El fin tiene que ser después del inicio');
                  } else if (!semanal && a.add(Duration(minutes: dur)).isBefore(DateTime.now())) {
                    set(() => error = 'Esa fecha ya pasó');
                  } else {
                    Navigator.pop(c, {
                      'id': previo?['id'] ?? DateTime.now().millisecondsSinceEpoch ~/ 1000,
                      'titulo': nombre.text.trim() == '' ? 'Sin nombre' : nombre.text.trim(),
                      'aula': aula.text.trim(),
                      'cuando': a.millisecondsSinceEpoch,
                      'duracion': dur,
                      'semanal': semanal,
                    });
                  }
                },
                child: const Text('Guardar')),
          ],
        );
      }),
    );
    if (nuevo == null) return;
    final sin = await guardar([...eventos.where((x) => x['id'] != nuevo['id']), nuevo]);
    if (mounted && sin.contains(nuevo['id'])) {
      aviso('Guardado, pero sin aviso: el momento de avisarte ya pasó.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final enAjustes = pantalla == 'ajustes';
    return PopScope(
      canPop: pantalla == 'lista',
      onPopInvokedWithResult: (salio, _) {
        if (!salio) setState(() => pantalla = 'lista');
      },
      child: Scaffold(
        backgroundColor: fondo,
        body: SafeArea(
          child: Stack(children: [
            NotificationListener<UserScrollNotification>(
              onNotification: (n) {
                if (n.metrics.axis == Axis.vertical && n.direction != ScrollDirection.idle) {
                  setState(() => barra = n.direction == ScrollDirection.forward);
                }
                return false;
              },
              child: ListView(
                key: ValueKey(pantalla),
                padding: EdgeInsets.fromLTRB(20, 24, 20, enAjustes ? 24 : 110),
                children: enAjustes ? ajustes() : (pantalla == 'tabla' ? tabla() : lista()),
              ),
            ),
            if (!enAjustes)
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: AnimatedSlide(
                  offset: Offset(0, barra ? 0 : 1.3),
                  duration: const Duration(milliseconds: 200),
                  child: Row(children: [
                    Expanded(
                        child: btn(pantalla == 'tabla' ? 'Lista' : 'Tabla',
                            () => setState(() => pantalla = pantalla == 'tabla' ? 'lista' : 'tabla'),
                            icono: pantalla == 'tabla' ? Icons.format_list_bulleted : Icons.window_outlined,
                            alto: 70)),
                    const SizedBox(width: 7),
                    Expanded(child: btn('Agregar', () => editar(), icono: Icons.add, alto: 70)),
                    const SizedBox(width: 7),
                    Expanded(
                        child: btn('Ajustes', () => setState(() => pantalla = 'ajustes'),
                            icono: Icons.settings_outlined, alto: 70)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class Perilla extends SliderComponentShape {
  const Perilla();
  @override
  Size getPreferredSize(bool a, bool b) => const Size(22, 22);
  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    context.canvas.drawCircle(center, 11, Paint()..color = const Color(0xFF1F1F1F));
    context.canvas.drawCircle(
        center,
        11,
        Paint()
          ..color = const Color(0xFF666666)
          ..style = PaintingStyle.stroke);
  }
}
