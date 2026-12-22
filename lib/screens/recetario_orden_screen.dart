import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/documento_emitido_aviso.dart';
import '../services/recetario_service.dart';
import '../theme/docya_theme.dart';
import '../widgets/docya_snackbar.dart';

class _OrdenTipo {
  final String id;
  final String label;
  final String desc;
  final IconData icon;
  final Color accent;
  final Map<String, List<String>> grupos;

  const _OrdenTipo({
    required this.id,
    required this.label,
    required this.desc,
    required this.icon,
    required this.accent,
    required this.grupos,
  });
}

const _ordenTipos = <_OrdenTipo>[
  _OrdenTipo(
    id: 'laboratorio',
    label: 'Laboratorio',
    desc: 'Analisis clinicos y cultivos',
    icon: PhosphorIconsRegular.clipboardText,
    accent: Color(0xFF14B8A6),
    grupos: {
      'Hematologia': [
        'Hemograma completo',
        'Coagulograma (APTT, TP, fibrinogeno)',
        'VSG (eritrosedimentacion)',
        'Reticulocitos',
      ],
      'Bioquimica': [
        'Glucemia en ayunas',
        'Hemoglobina glicosilada (HbA1c)',
        'Urea',
        'Creatinina',
        'Acido urico',
        'Perfil lipidico completo',
        'Transaminasas (TGO / TGP)',
        'Fosfatasa alcalina',
        'Bilirrubina total y directa',
      ],
      'Tiroides': [
        'TSH ultrasensible',
        'T3 libre',
        'T4 libre',
        'Anticuerpos antitiroideos (anti-TPO)',
      ],
      'Orina y rinon': [
        'Orina completa con sedimento',
        'Microalbuminuria',
        'Proteinuria de 24 hs',
        'Clearance de creatinina',
        'Urocultivo',
      ],
    },
  ),
  _OrdenTipo(
    id: 'imagenes',
    label: 'Imagenes',
    desc: 'Radiologia, ecografia, TAC y RMN',
    icon: PhosphorIconsRegular.fileText,
    accent: Color(0xFF60A5FA),
    grupos: {
      'Radiografia': [
        'Rx torax (frente y perfil)',
        'Rx columna cervical',
        'Rx columna dorsal',
        'Rx columna lumbar',
        'Rx rodilla',
        'Rx tobillo / pie',
        'Rx abdomen',
      ],
      'Ecografia': [
        'Eco abdominal completa',
        'Eco pelviana',
        'Eco renal y vias urinarias',
        'Eco tiroidea',
        'Eco partes blandas',
        'Eco doppler venoso miembros inferiores',
      ],
      'Tomografia (TAC)': [
        'TAC de craneo sin contraste',
        'TAC de torax',
        'TAC de abdomen y pelvis',
        'TAC de columna lumbar',
      ],
      'Resonancia (RMN)': [
        'RMN de cerebro',
        'RMN de columna lumbar',
        'RMN de columna cervical',
        'RMN de rodilla',
        'RMN de hombro',
      ],
    },
  ),
  _OrdenTipo(
    id: 'derivacion',
    label: 'Derivacion',
    desc: 'Interconsulta con especialidad',
    icon: PhosphorIconsRegular.stethoscope,
    accent: Color(0xFFA78BFA),
    grupos: {
      'Especialidades medicas': [
        'Cardiologia',
        'Neumonologia',
        'Gastroenterologia',
        'Endocrinologia',
        'Reumatologia',
        'Nefrologia',
        'Neurologia',
      ],
      'Especialidades quirurgicas': [
        'Traumatologia y Ortopedia',
        'Cirugia general',
        'Cirugia vascular',
        'Urologia',
        'Ginecologia',
        'Oftalmologia',
      ],
      'Salud mental': ['Psiquiatria', 'Psicologia clinica'],
      'Rehabilitacion': [
        'Kinesiologia y fisioterapia',
        'Fonoaudiologia',
        'Nutricion y dietetica',
      ],
    },
  ),
];

const _prioridades = ['Normal', 'Preferencial', 'Urgente'];
const _cie10Comunes = [
  ('J06.9', 'IVAS'),
  ('E11.9', 'DBT tipo 2'),
  ('I10', 'HTA esencial'),
  ('E88.9', 'S. metabolico'),
  ('M54.5', 'Lumbalgia'),
  ('J18.9', 'Neumonia'),
  ('K29.7', 'Gastritis'),
];

class _EstudioDraft {
  final String nombre;
  final TextEditingController obsCtrl;

  _EstudioDraft(this.nombre, [String obs = ''])
      : obsCtrl = TextEditingController(text: obs);

  void dispose() => obsCtrl.dispose();
}

InputDecoration _inp(String label, {String? hint}) {
  final t = DocYaColors(DocYaThemeNotifier.instance.value);
  return InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: GoogleFonts.manrope(color: t.textMuted),
    hintStyle: GoogleFonts.manrope(color: t.textMuted.withValues(alpha: 0.7)),
    filled: true,
    fillColor: t.input,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: t.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: t.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: t.teal),
    ),
  );
}

class RecetarioOrdenScreen extends StatefulWidget {
  final RecetarioPaciente paciente;
  final int? consultaId;

  const RecetarioOrdenScreen({
    super.key,
    required this.paciente,
    this.consultaId,
  });

  @override
  State<RecetarioOrdenScreen> createState() => _RecetarioOrdenScreenState();
}

class _RecetarioOrdenScreenState extends State<RecetarioOrdenScreen> {
  final _diagnosticoCtrl = TextEditingController();
  final _cie10Ctrl = TextEditingController();
  final _indicacionesCtrl = TextEditingController();
  final _estudioLibreCtrl = TextEditingController();
  late final TextEditingController _obraSocialCtrl;
  late final TextEditingController _planCtrl;
  late final TextEditingController _credencialCtrl;
  final List<_EstudioDraft> _estudios = [];

  String _tipoId = 'laboratorio';
  String _prioridad = 'Normal';
  String? _grupoActivo;
  bool _saving = false;

  _OrdenTipo get _tipo => _ordenTipos.firstWhere((item) => item.id == _tipoId);

  @override
  void initState() {
    super.initState();
    _obraSocialCtrl =
        TextEditingController(text: widget.paciente.obraSocial ?? '');
    _planCtrl = TextEditingController(text: widget.paciente.plan ?? '');
    _credencialCtrl =
        TextEditingController(text: widget.paciente.nroCredencial ?? '');
  }

  @override
  void dispose() {
    _diagnosticoCtrl.dispose();
    _cie10Ctrl.dispose();
    _indicacionesCtrl.dispose();
    _estudioLibreCtrl.dispose();
    _obraSocialCtrl.dispose();
    _planCtrl.dispose();
    _credencialCtrl.dispose();
    for (final estudio in _estudios) {
      estudio.dispose();
    }
    super.dispose();
  }

  void _setTipo(String id) {
    if (_tipoId == id) return;
    setState(() {
      for (final estudio in _estudios) {
        estudio.dispose();
      }
      _estudios.clear();
      _grupoActivo = null;
      _tipoId = id;
    });
  }

  void _toggleEstudio(String nombre) {
    final index = _estudios.indexWhere((item) => item.nombre == nombre);
    setState(() {
      if (index >= 0) {
        _estudios.removeAt(index).dispose();
      } else {
        _estudios.add(_EstudioDraft(nombre));
      }
    });
  }

  void _agregarLibre() {
    final nombre = _estudioLibreCtrl.text.trim();
    if (nombre.isEmpty ||
        _estudios
            .any((item) => item.nombre.toLowerCase() == nombre.toLowerCase())) {
      return;
    }
    setState(() {
      _estudios.add(_EstudioDraft(nombre));
      _estudioLibreCtrl.clear();
    });
  }

  Future<void> _emitir() async {
    if (_estudios.isEmpty) {
      DocYaSnackbar.show(context,
          title: 'Orden medica',
          message: 'Agrega al menos un estudio o especialidad.',
          type: SnackType.warning);
      return;
    }
    if (_diagnosticoCtrl.text.trim().length < 3) {
      DocYaSnackbar.show(context,
          title: 'Orden medica',
          message: 'Completa el diagnostico o motivo clinico.',
          type: SnackType.warning);
      return;
    }

    setState(() => _saving = true);
    try {
      final result = await RecetarioService.instance.emitirOrden(
        pacienteId: widget.paciente.id,
        consultaId: widget.consultaId,
        tipoOrden: _tipoId,
        estudios: _estudios
            .map((item) => RecetarioEstudioOrden(
                  nombre: item.nombre,
                  obs: item.obsCtrl.text.trim(),
                ))
            .toList(),
        diagnostico: _diagnosticoCtrl.text.trim(),
        cie10: _cie10Ctrl.text.trim(),
        indicaciones: _indicacionesCtrl.text.trim(),
        prioridad: _prioridad,
        obraSocial: _obraSocialCtrl.text.trim(),
        plan: _planCtrl.text.trim(),
        nroCredencial: _credencialCtrl.text.trim(),
      );

      if (!mounted) return;
      await mostrarAvisoDocumentoEmitido(context, 'orden', result.id);
      if (!mounted) return;

      final ok = await launchUrl(Uri.parse(result.htmlUrl),
          mode: LaunchMode.externalApplication);
      if (!ok) throw Exception('No se pudo abrir la orden generada.');

      if (!mounted) return;
      setState(() => _saving = false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      DocYaSnackbar.show(context,
          title: 'Orden medica',
          message: e.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DocYaThemeNotifier.instance,
      builder: (context, isDark, _) => _buildScaffold(isDark),
    );
  }

  Widget _buildScaffold(bool isDark) {
    final t = DocYaColors(isDark);
    return Scaffold(
      backgroundColor: t.bg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: t.textMain,
        title: Text('Ordenes medicas',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
          children: [
            _PatientHeader(paciente: widget.paciente),
            const SizedBox(height: 18),
            _Card(
              title: 'Cobertura (opcional)',
              icon: PhosphorIconsRegular.identificationCard,
              iconColor: t.teal,
              child: Column(
                children: [
                  TextField(
                    controller: _obraSocialCtrl,
                    style: GoogleFonts.manrope(color: t.textMain),
                    decoration: _inp('Obra social o prepaga',
                        hint: 'Podés dejarla vacía'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _planCtrl,
                    style: GoogleFonts.manrope(color: t.textMain),
                    decoration: _inp('Plan', hint: 'Opcional'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _credencialCtrl,
                    style: GoogleFonts.manrope(color: t.textMain),
                    decoration: _inp('Número de afiliado', hint: 'Opcional'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Card(
              title: 'Tipo de orden',
              icon: PhosphorIconsRegular.clipboardText,
              iconColor: t.teal,
              child: Column(
                children: _ordenTipos
                    .map((item) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _TipoTile(
                            item: item,
                            selected: item.id == _tipoId,
                            onTap: () => _setTipo(item.id),
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 14),
            _Card(
              title: 'Estudios o especialidad',
              icon: _tipo.icon,
              iconColor: _tipo.accent,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _grupoActivo,
                    dropdownColor: t.surface,
                    style: GoogleFonts.manrope(color: t.textMain),
                    decoration: _inp('Grupo'),
                    items: _tipo.grupos.keys
                        .map((item) =>
                            DropdownMenuItem(value: item, child: Text(item)))
                        .toList(),
                    onChanged: (v) => setState(() => _grupoActivo = v),
                  ),
                  if (_grupoActivo != null) ...[
                    const SizedBox(height: 12),
                    ..._tipo.grupos[_grupoActivo]!.map((item) {
                      final selected =
                          _estudios.any((estudio) => estudio.nombre == item);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ChoiceRow(
                          label: item,
                          selected: selected,
                          accent: _tipo.accent,
                          onTap: () => _toggleEstudio(item),
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _estudioLibreCtrl,
                          style: GoogleFonts.manrope(color: t.textMain),
                          decoration: _inp('Agregar libre',
                              hint: 'Ej: Dosaje de vitamina D'),
                          onSubmitted: (_) => _agregarLibre(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _IconButtonBox(
                        icon: PhosphorIconsRegular.plus,
                        color: _tipo.accent,
                        onTap: _agregarLibre,
                      ),
                    ],
                  ),
                  if (_estudios.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text('Orden actual (${_estudios.length})',
                        style: GoogleFonts.manrope(
                            color: t.textMuted,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1)),
                    const SizedBox(height: 10),
                    ..._estudios.map((item) => _EstudioCard(
                          estudio: item,
                          accent: _tipo.accent,
                          onRemove: () => _toggleEstudio(item.nombre),
                        )),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Card(
              title: 'Datos clinicos',
              icon: PhosphorIconsRegular.stethoscope,
              iconColor: _tipo.accent,
              child: Column(
                children: [
                  TextField(
                    controller: _diagnosticoCtrl,
                    maxLines: 3,
                    style: GoogleFonts.manrope(color: t.textMain),
                    decoration: _inp('Diagnostico / motivo',
                        hint: 'Ej: HTA. Solicito control cardiovascular.'),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _cie10Comunes
                        .map((item) => _SmallChip(
                              label: '${item.$1} ${item.$2}',
                              selected: _cie10Ctrl.text == item.$1,
                              accent: _tipo.accent,
                              onTap: () => setState(() {
                                _cie10Ctrl.text =
                                    _cie10Ctrl.text == item.$1 ? '' : item.$1;
                              }),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _cie10Ctrl,
                    style: GoogleFonts.manrope(color: t.textMain),
                    decoration: _inp('CIE-10', hint: 'Opcional'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _indicacionesCtrl,
                    maxLines: 3,
                    style: GoogleFonts.manrope(color: t.textMain),
                    decoration: _inp('Indicaciones',
                        hint: 'Ayuno, preparacion o comentarios.'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: _prioridades
                        .map((item) => Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: _PriorityPill(
                                  label: item,
                                  selected: _prioridad == item,
                                  onTap: () =>
                                      setState(() => _prioridad = item),
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _GradientButton(
              icon: PhosphorIconsRegular.sealCheck,
              label: _saving ? 'Generando orden...' : 'Generar orden medica',
              busy: _saving,
              onTap: _saving ? null : _emitir,
            ),
          ],
        ),
      ),
    );
  }
}

class _PatientHeader extends StatelessWidget {
  final RecetarioPaciente paciente;

  const _PatientHeader({required this.paciente});

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    final initial =
        paciente.fullName.isEmpty ? 'P' : paciente.fullName[0].toUpperCase();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: t.surface, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [Color(0xFF00D4A8), Color(0xFF0091FF)]),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(initial,
              style: GoogleFonts.manrope(
                  color: const Color(0xFF032229),
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PACIENTE',
                style: GoogleFonts.manrope(
                    color: t.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1)),
            const SizedBox(height: 4),
            Text(paciente.fullName,
                style: GoogleFonts.manrope(
                    color: t.textMain,
                    fontSize: 16,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(paciente.shortDocument,
                style: GoogleFonts.manrope(color: t.textMuted, fontSize: 12)),
          ]),
        ),
        Icon(PhosphorIconsRegular.clipboardText, color: t.teal, size: 20),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color iconColor;
  final Widget child;

  const _Card({
    required this.title,
    required this.icon,
    required this.iconColor,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
          color: t.surface, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: iconColor, size: 18),
          const SizedBox(width: 8),
          Text(title,
              style: GoogleFonts.manrope(
                  color: t.textMain,
                  fontSize: 15,
                  fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 16),
        child,
      ]),
    );
  }
}

class _TipoTile extends StatelessWidget {
  final _OrdenTipo item;
  final bool selected;
  final VoidCallback onTap;

  const _TipoTile({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: selected ? item.accent.withValues(alpha: 0.10) : t.input,
          border: Border.all(
              color: selected ? item.accent.withValues(alpha: 0.42) : t.border),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: item.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(item.icon, color: item.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.label,
                  style: GoogleFonts.manrope(
                      color: t.textMain,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5)),
              const SizedBox(height: 3),
              Text(item.desc,
                  style: GoogleFonts.manrope(color: t.textMuted, fontSize: 12)),
            ]),
          ),
          Icon(
            selected
                ? PhosphorIconsRegular.checkCircle
                : PhosphorIconsRegular.circle,
            color: selected ? item.accent : t.textMuted.withValues(alpha: 0.5),
            size: 20,
          ),
        ]),
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _ChoiceRow({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.10) : t.input,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? accent.withValues(alpha: 0.35) : t.border),
        ),
        child: Row(children: [
          Icon(
              selected
                  ? PhosphorIconsRegular.checkSquare
                  : PhosphorIconsRegular.square,
              color: selected ? accent : t.textMuted,
              size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(label,
                style: GoogleFonts.manrope(
                    color: selected ? accent : t.textMain,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 13)),
          ),
        ]),
      ),
    );
  }
}

class _EstudioCard extends StatelessWidget {
  final _EstudioDraft estudio;
  final Color accent;
  final VoidCallback onRemove;

  const _EstudioCard({
    required this.estudio,
    required this.accent,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.input,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(children: [
        Row(children: [
          Expanded(
            child: Text(estudio.nombre,
                style: GoogleFonts.manrope(
                    color: t.textMain,
                    fontSize: 13,
                    fontWeight: FontWeight.w700)),
          ),
          GestureDetector(
            onTap: onRemove,
            child: Icon(PhosphorIconsRegular.x, color: t.textMuted, size: 17),
          ),
        ]),
        const SizedBox(height: 8),
        TextField(
          controller: estudio.obsCtrl,
          style: GoogleFonts.manrope(color: t.textMain, fontSize: 12.5),
          decoration: _inp('Observacion', hint: 'Opcional'),
        ),
      ]),
    );
  }
}

class _SmallChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  const _SmallChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.12) : t.input,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: selected ? accent.withValues(alpha: 0.38) : t.border),
        ),
        child: Text(label,
            style: GoogleFonts.manrope(
                color: selected ? accent : t.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _PriorityPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PriorityPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  Color get _color => switch (label) {
        'Urgente' => const Color(0xFFEF4444),
        'Preferencial' => const Color(0xFFF59E0B),
        _ => const Color(0xFF14B8A6),
      };

  @override
  Widget build(BuildContext context) {
    final t = DocYaColors(DocYaThemeNotifier.instance.value);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? _color.withValues(alpha: 0.12) : t.input,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: selected ? _color.withValues(alpha: 0.4) : t.border),
        ),
        child: Text(label,
            style: GoogleFonts.manrope(
                color: selected ? _color : t.textMuted,
                fontSize: 12,
                fontWeight: FontWeight.w800)),
      ),
    );
  }
}

class _IconButtonBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _IconButtonBox({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 50,
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: const Color(0xFF032229), size: 18),
      ),
    );
  }
}

class _GradientButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool busy;

  const _GradientButton({
    required this.icon,
    required this.label,
    this.onTap,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 15),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF00D4A8), Color(0xFF0091FF)]),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (busy)
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Color(0xFF032229)),
            )
          else
            Icon(icon, color: const Color(0xFF032229), size: 17),
          const SizedBox(width: 8),
          Text(label,
              style: GoogleFonts.manrope(
                  color: const Color(0xFF032229),
                  fontSize: 15,
                  fontWeight: FontWeight.w800)),
        ]),
      ),
    );
  }
}
