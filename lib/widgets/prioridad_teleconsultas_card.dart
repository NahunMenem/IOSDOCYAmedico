import 'package:flutter/material.dart';

import '../theme/docya_theme.dart';
import 'pro_ui.dart';

class PrioridadTeleconsultasCard extends StatelessWidget {
  const PrioridadTeleconsultasCard({super.key, required this.estado});

  final Map<String, dynamic> estado;

  @override
  Widget build(BuildContext context) {
    final priority = _Prioridad(estado);
    final theme = Theme.of(context);
    const colorEnlace = Color(0xFF006B60);
    final teleconsultas = priority.teleconsultas == 1
        ? '1 teleconsulta este mes'
        : '${priority.teleconsultas} teleconsultas este mes';
    return Card(
      color: Colors.white.withOpacity(0.95),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 5,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => MiPrioridadScreen(estado: estado),
        )),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.bolt, color: priority.color(context), size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      priority.titulo,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: Colors.black87,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              Text(teleconsultas,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.black54)),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text('¿Cómo funciona mi prioridad?',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: colorEnlace)),
                  ),
                  const Icon(Icons.chevron_right, color: colorEnlace, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MiPrioridadScreen extends StatelessWidget {
  const MiPrioridadScreen({super.key, required this.estado});

  final Map<String, dynamic> estado;

  @override
  Widget build(BuildContext context) {
    final p = _Prioridad(estado);
    final theme = Theme.of(context);
    final colors = DocYaColors(theme.brightness == Brightness.dark);
    final date = p.finMes;
    const meses = [
      'enero',
      'febrero',
      'marzo',
      'abril',
      'mayo',
      'junio',
      'julio',
      'agosto',
      'septiembre',
      'octubre',
      'noviembre',
      'diciembre',
    ];
    final mes =
        date == null ? null : '${meses[date.month - 1]} de ${date.year}';
    final fin =
        date == null ? 'fin de mes' : '${date.day} de ${meses[date.month - 1]}';
    final alta = p.colorNivel(colors, 'alta');
    final baja = p.colorNivel(colors, 'baja');
    final actual = p.colorNivel(colors, p.nivel);
    final ejemplo = p.umbralMedio + p.umbralBajo;
    final aplicaObjetivo = p.oportunidad || p.beneficio;
    final texto = theme.textTheme.apply(
      bodyColor: colors.textMain,
      displayColor: colors.textMain,
    );
    final titulo = texto.titleLarge?.copyWith(fontWeight: FontWeight.w800);

    final contenido = SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PanelPrioridad(
                    color: Color.alphaBlend(
                        actual.withValues(alpha: .12), colors.surface),
                    padding: 20,
                    children: [
                      Icon(Icons.bolt_rounded, size: 42, color: actual),
                      if (mes != null) ...[
                        const SizedBox(height: 6),
                        Text(mes.toUpperCase(), style: texto.labelMedium),
                      ],
                      const SizedBox(height: 6),
                      Text(p.titulo,
                          style: titulo, textAlign: TextAlign.center),
                      Text(_segundos(p.demora),
                          style: texto.displaySmall?.copyWith(
                            color: actual,
                            fontWeight: FontWeight.w900,
                          ),
                          textAlign: TextAlign.center),
                      Text(
                        p.demora == 0
                            ? 'Recibís avisos de teleconsultas sin retraso automático.'
                            : 'De retraso automático para recibir avisos de nuevas teleconsultas.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Divider(color: colors.border),
                      Row(children: [
                        Expanded(
                            child: _IndicadorPrioridad(
                          valor: '${p.teleconsultas}',
                          etiqueta: 'Teleconsultas',
                        )),
                        if (aplicaObjetivo)
                          Expanded(
                              child: _IndicadorPrioridad(
                            valor: '${p.domicilios}/${p.objetivo}',
                            etiqueta: 'Domicilios',
                          )),
                      ]),
                    ],
                  ),
                  if (!aplicaObjetivo) ...[
                    const SizedBox(height: 12),
                    const _NotaPrioridad(
                      icono: Icons.verified_user_outlined,
                      titulo: 'Conservás la prioridad alta',
                      detalle:
                          'Si no tuviste oportunidades reales de atender a domicilio o estás fuera de cobertura, el programa no agrega retrasos.',
                    ),
                  ],
                  const SizedBox(height: 24),
                  Text('¿Cómo funciona?', style: titulo),
                  const SizedBox(height: 8),
                  const Text(
                      'Estos niveles se aplican si tuviste oportunidades de atender a domicilio y todavía no completaste tu objetivo del mes.'),
                  const SizedBox(height: 12),
                  _NivelPrioridad(
                    fondo: colors.surface,
                    acento: alta,
                    titulo: 'Prioridad alta',
                    demora: 0,
                    detalle:
                        'Tus primeras ${p.umbralMedio} teleconsultas del mes llegan sin retraso automático.',
                  ),
                  const SizedBox(height: 8),
                  _NivelPrioridad(
                    fondo: colors.surface,
                    acento: p.colorNivel(colors, 'media'),
                    titulo: 'Prioridad media',
                    demora: p.demoraMedia,
                    detalle:
                        'Después de completar ${p.umbralMedio} teleconsultas, las nuevas solicitudes llegan con ${_segundos(p.demoraMedia)} de retraso automático.',
                  ),
                  const SizedBox(height: 8),
                  _NivelPrioridad(
                    fondo: colors.surface,
                    acento: baja,
                    titulo: 'Prioridad baja',
                    demora: p.demoraBaja,
                    detalle:
                        'Después de completar ${p.umbralBajo} teleconsultas, las nuevas solicitudes llegan con ${_segundos(p.demoraBaja)} de retraso automático.',
                  ),
                  if (aplicaObjetivo) ...[
                    const SizedBox(height: 20),
                    _PanelPrioridad(
                      color: Color.alphaBlend(
                          alta.withValues(alpha: .22), colors.surface),
                      padding: 20,
                      children: [
                        Icon(Icons.home_outlined, color: alta, size: 40),
                        const SizedBox(height: 8),
                        Text(
                          'Atender a domicilio tiene su ventaja',
                          style: titulo,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          p.beneficio
                              ? 'Ya ganaste este beneficio por atender a domicilio. Recibís avisos de nuevas teleconsultas sin retraso automático hasta el $fin.'
                              : p.objetivo == 1
                                  ? 'Valoramos el tiempo que dedicás a trasladarte y atender en persona. Con una consulta a domicilio, ganás el beneficio de recibir avisos de nuevas teleconsultas sin retraso automático hasta fin de mes.'
                                  : 'Valoramos el tiempo que dedicás a trasladarte y atender en persona. Al completar ${p.objetivo} consultas a domicilio, ganás el beneficio de recibir avisos de nuevas teleconsultas sin retraso automático hasta fin de mes.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 14),
                        _PanelPrioridad(
                          color: colors.input,
                          children: [
                            Text('0 segundos',
                                style: titulo?.copyWith(color: alta)),
                            const Text('Sin límite de teleconsultas',
                                textAlign: TextAlign.center),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text('Un ejemplo sencillo', style: titulo),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            child: _ComparacionPrioridad(
                          titulo: 'Antes',
                          consultas: ejemplo,
                          domicilios: 0,
                          demora: p.demoraBaja,
                          acento: baja,
                          fondo: colors.surface,
                        )),
                        const SizedBox(width: 8),
                        Expanded(
                            child: _ComparacionPrioridad(
                          titulo: 'Después',
                          consultas: ejemplo,
                          domicilios: p.objetivo,
                          demora: 0,
                          acento: alta,
                          fondo: colors.surface,
                        )),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                        'Ejemplo para un profesional que tuvo oportunidades de atender a domicilio.',
                        style: texto.bodySmall),
                  ],
                  const SizedBox(height: 24),
                  Text('Qué más tener en cuenta', style: titulo),
                  const SizedBox(height: 12),
                  if (aplicaObjetivo) ...[
                    const _NotaPrioridad(
                      icono: Icons.verified_user_outlined,
                      titulo: '¿No recibiste solicitudes de domicilio?',
                      detalle:
                          'Si no tuviste oportunidades reales, conservás tu prioridad alta.',
                    ),
                    const SizedBox(height: 12),
                    const _NotaPrioridad(
                      icono: Icons.map_outlined,
                      titulo: '¿Trabajás fuera de nuestra cobertura?',
                      detalle:
                          'No se aplica el requisito de realizar domicilios.',
                    ),
                    const SizedBox(height: 12),
                  ],
                  const _NotaPrioridad(
                    icono: Icons.calendar_today_outlined,
                    titulo: 'Cada mes empezás de nuevo',
                    detalle:
                        'El primer día del mes se reinicia automáticamente tu prioridad.',
                  ),
                  const SizedBox(height: 12),
                  const _NotaPrioridad(
                    icono: Icons.notifications_outlined,
                    titulo: 'Si sos el único médico disponible',
                    detalle:
                        'Si sos el único que puede recibir la solicitud, el programa no agrega retraso. La prioridad no garantiza un orden de recepción.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        foregroundColor: colors.textMain,
        iconTheme: IconThemeData(color: colors.textMain),
        title: Text('Mi prioridad', style: titulo),
        surfaceTintColor: Colors.transparent,
      ),
      body: DefaultTextStyle(
        style: texto.bodyMedium!,
        child: colors.dark ? ProBackground(child: contenido) : contenido,
      ),
    );
  }
}

String _segundos(int valor) => valor == 1 ? '1 segundo' : '$valor segundos';

class _PanelPrioridad extends StatelessWidget {
  const _PanelPrioridad(
      {required this.color, required this.children, this.padding = 14});

  final Color color;
  final List<Widget> children;
  final double padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: EdgeInsets.all(padding),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final child in children) Center(child: child),
          ]),
        ),
      );
}

class _IndicadorPrioridad extends StatelessWidget {
  const _IndicadorPrioridad({required this.valor, required this.etiqueta});
  final String valor;
  final String etiqueta;

  @override
  Widget build(BuildContext context) => Column(children: [
        Text(valor,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
        Text(etiqueta, textAlign: TextAlign.center),
      ]);
}

class _NivelPrioridad extends StatelessWidget {
  const _NivelPrioridad({
    required this.fondo,
    required this.acento,
    required this.titulo,
    required this.demora,
    required this.detalle,
  });

  final Color fondo;
  final Color acento;
  final String titulo;
  final int demora;
  final String detalle;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: fondo,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.bolt_rounded, color: acento),
            const SizedBox(width: 6),
            Expanded(
                child: Text(titulo,
                    style: const TextStyle(fontWeight: FontWeight.w800))),
            Text('$demora s',
                style: TextStyle(color: acento, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 6),
          Text(detalle),
        ]),
      );
}

class _ComparacionPrioridad extends StatelessWidget {
  const _ComparacionPrioridad({
    required this.titulo,
    required this.consultas,
    required this.domicilios,
    required this.demora,
    required this.acento,
    required this.fondo,
  });

  final String titulo;
  final int consultas;
  final int domicilios;
  final int demora;
  final Color acento;
  final Color fondo;

  @override
  Widget build(BuildContext context) => _PanelPrioridad(
        color: Color.alphaBlend(acento.withValues(alpha: .10), fondo),
        padding: 10,
        children: [
          Text(titulo,
              style: TextStyle(color: acento, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          _IndicadorPrioridad(valor: '$consultas', etiqueta: 'Teleconsultas'),
          const SizedBox(height: 4),
          Text('$domicilios ${domicilios == 1 ? 'domicilio' : 'domicilios'}',
              textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(_segundos(demora),
              style: TextStyle(
                  color: acento, fontSize: 18, fontWeight: FontWeight.w800),
              textAlign: TextAlign.center),
          const Text('de retraso automático', textAlign: TextAlign.center),
        ],
      );
}

class _NotaPrioridad extends StatelessWidget {
  const _NotaPrioridad(
      {required this.icono, required this.titulo, required this.detalle});
  final IconData icono;
  final String titulo;
  final String detalle;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(detalle),
            ],
          )),
        ],
      );
}

class _Prioridad {
  const _Prioridad(this.data);

  final Map<String, dynamic> data;
  bool get beneficio => data['beneficio'] == true;
  bool get oportunidad => data['oportunidad'] == true;
  int get teleconsultas => data['teleconsultas'] as int;
  int get domicilios => data['domicilios'] as int;
  int get objetivo => data['objetivo'] as int;
  int get demora => data['demora_automatica'] as int;
  int get umbralMedio => data['umbral_medio'] as int;
  int get umbralBajo => data['umbral_bajo'] as int;
  int get demoraMedia => data['demora_media'] as int;
  int get demoraBaja => data['demora_baja'] as int;

  DateTime? get finMes {
    final next = DateTime.tryParse(data['vence'] as String);
    return next == null ? null : DateTime(next.year, next.month, 0);
  }

  String get nivel => data['nivel'] as String;
  String get titulo => switch (nivel) {
        'media' => 'Prioridad media',
        'baja' => 'Prioridad baja',
        _ => 'Prioridad alta',
      };

  Color color(BuildContext context) =>
      colorNivel(const DocYaColors(false), nivel);

  Color colorNivel(DocYaColors colors, String nivel) => switch (nivel) {
        'media' => colors.amber,
        'baja' => (colors.dark
            ? Color.alphaBlend(
                colors.textMain.withValues(alpha: .26), colors.red)
            : colors.red),
        _ => colors.dark ? ProPalette.primary : const Color(0xFF006B60),
      };
}
