import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';

class PerfilProfesionalScreen extends StatefulWidget {
  final String medicoId;
  const PerfilProfesionalScreen({super.key, required this.medicoId});
  @override
  State<PerfilProfesionalScreen> createState() =>
      _PerfilProfesionalScreenState();
}

class _PerfilProfesionalScreenState extends State<PerfilProfesionalScreen> {
  bool _loading = true, _saving = false, _pending = false;
  bool _declaraSinEspecialidad = false;
  Map<String, dynamic> _legacy = const {};
  List<Map<String, dynamic>> _licenses = [],
      _specialties = [],
      _subspecialties = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Map<String, String>> _headers() async {
    final prefs = await SharedPreferences.getInstance();
    final token =
        prefs.getString('token') ?? prefs.getString('auth_token_medico') ?? '';
    return {
      'Content-Type': 'application/json',
      if (token.isNotEmpty) 'Authorization': 'Bearer $token'
    };
  }

  List<Map<String, dynamic>> _maps(dynamic value) =>
      (value as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final response = await http.get(
          Uri.parse('$API_URL/auth/medico/${widget.medicoId}/credenciales'),
          headers: await _headers());
      if (response.statusCode != 200) throw Exception(response.body);
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _legacy = Map<String, dynamic>.from(data['legacy'] ?? const {});
        _licenses = _maps(data['matriculas']);
        _specialties = _maps(data['especialidades']);
        _subspecialties = _maps(data['subespecialidades']);
        _declaraSinEspecialidad = data['declara_sin_especialidad'] == true;
        _pending = data['migration_pending'] == true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _notice('No pudimos cargar tus credenciales',
          'Probá nuevamente en unos minutos.', SnackType.error);
    }
  }

  Future<bool> _send(
      String method, String path, Map<String, dynamic> body) async {
    setState(() => _saving = true);
    try {
      final request = http.Request(method, Uri.parse('$API_URL$path'))
        ..headers.addAll(await _headers())
        ..body = jsonEncode(body);
      final response = await http.Response.fromStream(await request.send());
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final decoded = jsonDecode(response.body);
        throw Exception(decoded is Map ? decoded['detail'] : response.body);
      }
      await _load();
      return true;
    } catch (error) {
      if (mounted) {
        _notice('No se pudo guardar',
            error.toString().replaceFirst('Exception: ', ''), SnackType.error);
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _notice(String title, String message, SnackType type) =>
      DocYaSnackbar.show(context, title: title, message: message, type: type);

  Future<void> _guardarDeclaracionSinEspecialidad(bool value) async {
    final saved = await _send(
      'PUT',
      '/auth/medico/${widget.medicoId}/credenciales/perfil',
      {'declara_sin_especialidad': value},
    );
    if (saved && mounted) {
      _notice(
        'Perfil actualizado',
        value
            ? 'Registramos que no tenés una especialidad para informar.'
            : 'Ya podés cargar una especialidad en tu perfil.',
        SnackType.success,
      );
    }
  }

  Widget _sinEspecialidadCard() => ProGlassCard(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Icon(
              PhosphorIconsRegular.info,
              color: ProPalette.accent,
              size: 21,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No tengo una especialidad para informar',
                    style: _font(size: 14, weight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Podés agregarla más adelante si comenzás una formación.',
                    style: _font(color: ProPalette.textMuted, size: 12, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: _declaraSinEspecialidad,
              activeTrackColor: ProPalette.accent,
              onChanged: _saving ? null : _guardarDeclaracionSinEspecialidad,
            ),
          ],
        ),
      );

  Future<void> _addLicense() async {
    final draft = await Navigator.of(context).push<_LicenseDraft>(
        MaterialPageRoute(builder: (_) => const _LicenseEditor()));
    if (draft == null || !mounted) return;
    if (await _send(
            'POST',
            '/auth/medico/${widget.medicoId}/credenciales/matriculas',
            {'jurisdiccion': draft.jurisdiction, 'numero': draft.number}) &&
        mounted) {
      _notice('Listo', 'Matrícula enviada a revisión.', SnackType.success);
    }
  }

  Future<void> _addTraining({Map<String, dynamic>? parent}) async {
    final draft =
        await Navigator.of(context).push<_TrainingDraft>(MaterialPageRoute(
            builder: (_) => _TrainingEditor(
                  title: parent == null
                      ? 'Agregar especialidad'
                      : 'Agregar subespecialidad',
                  label: parent == null ? 'Especialidad' : 'Subespecialidad',
                  parent: parent?['nombre']?.toString(),
                )));
    if (draft == null || !mounted) return;
    final sub = parent != null;
    final body = draft.createBody(parentId: parent?['id']);
    if (await _send(
            'POST',
            '/auth/medico/${widget.medicoId}/credenciales/${sub ? 'subespecialidades' : 'especialidades'}',
            body) &&
        mounted) {
      _notice('Listo', '${sub ? 'Subespecialidad' : 'Especialidad'} guardada.',
          SnackType.success);
    }
  }

  Future<void> _editTraining(Map<String, dynamic> item,
      {required bool sub}) async {
    final draft =
        await Navigator.of(context).push<_TrainingDraft>(MaterialPageRoute(
            builder: (_) => _TrainingEditor(
                  title: 'Actualizar formación',
                  label: sub ? 'Subespecialidad' : 'Especialidad',
                  lockName: true,
                  name: item['nombre']?.toString(),
                  state: item['estado_formacion']?.toString(),
                  year: (sub ? item['anio_formacion'] : item['anio_residencia'])
                      ?.toString(),
                  institution: item['institucion']?.toString(),
                  registry: item['registro_especifico']?.toString(),
                )));
    if (draft == null || !mounted) return;
    if (await _send(
            'PUT',
            '/auth/medico/${widget.medicoId}/credenciales/${sub ? 'subespecialidades' : 'especialidades'}/${item['id']}',
            draft.updateBody(sub)) &&
        mounted) {
      _notice('Listo', 'Formación actualizada.', SnackType.success);
    }
  }

  Future<void> _addSubspecialty() async {
    if (_specialties.isEmpty) return;
    final parent = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: ProPalette.bgSurface,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
          child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
              children: [
            Text('Elegí la especialidad principal',
                style: _font(size: 18, weight: FontWeight.w800)),
            const SizedBox(height: 8),
            ..._specialties.map((item) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item['nombre']?.toString() ?? 'Especialidad',
                    style: _font()),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(sheet, item))),
          ])),
    );
    if (parent != null && mounted) _addTraining(parent: parent);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: ProPalette.bgBase,
        appBar: AppBar(
            backgroundColor: ProPalette.bgBase,
            foregroundColor: ProPalette.textMain,
            elevation: 0,
            title: Text('Mi perfil profesional',
                style: _font(weight: FontWeight.w800))),
        body: _loading
            ? const Center(
                child: CircularProgressIndicator(color: ProPalette.accent))
            : RefreshIndicator(
                color: ProPalette.accent,
                onRefresh: _load,
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      const ProEyebrow(text: 'Credenciales médicas'),
                      const SizedBox(height: 8),
                      Text('Mi perfil profesional',
                          style: _font(size: 26, weight: FontWeight.w800)),
                      const SizedBox(height: 22),
                      if (_pending)
                        _pendingCard()
                      else ...[
                        _section(
                            icon: PhosphorIconsRegular.identificationCard,
                            title: 'Matrículas',
                            action: '+ Agregar matrícula',
                            onAction: _addLicense,
                            children: [
                              if (_licenses.isEmpty &&
                                  _legacyMatricula.isNotEmpty)
                                _licenseCard(
                                    'Nacional',
                                    _legacyMatricula,
                                    _legacy['matricula_validada'] == true
                                        ? 'verificada'
                                        : 'pendiente_revision'),
                              ..._licenses.map((item) => _licenseCard(
                                  item['jurisdiccion']?.toString() ??
                                      'Sin jurisdicción',
                                  item['numero']?.toString() ?? '—',
                                  item['estado_verificacion']?.toString() ??
                                      'pendiente_revision')),
                              if (_licenses.isEmpty && _legacyMatricula.isEmpty)
                                _empty('Todavía no registraste matrículas.'),
                            ]),
                        const SizedBox(height: 14),
                        _section(
                            icon: PhosphorIconsRegular.stethoscope,
                            title: 'Especialidades',
                            action: '+ Agregar especialidad',
                            onAction: () => _addTraining(),
                            children: [
                              if (_specialties.isEmpty) ...[
                                _empty('Todavía no registraste especialidades.'),
                                _sinEspecialidadCard(),
                              ],
                              ..._specialties.map(
                                  (item) => _trainingCard(item, sub: false)),
                            ]),
                        const SizedBox(height: 14),
                        _section(
                            icon: PhosphorIconsRegular.treeStructure,
                            title: 'Subespecialidades',
                            action: '+ Agregar subespecialidad',
                            onAction:
                                _specialties.isEmpty ? null : _addSubspecialty,
                            children: [
                              if (_subspecialties.isEmpty)
                                _empty(
                                    'Todavía no registraste subespecialidades.'),
                              ..._subspecialties.map(
                                  (item) => _trainingCard(item, sub: true)),
                            ]),
                      ],
                    ]),
              ),
      );

  String get _legacyMatricula => _legacy['matricula']?.toString().trim() ?? '';
  Widget _pendingCard() => ProGlassCard(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.schedule_rounded, color: Colors.amber),
        const SizedBox(width: 12),
        Expanded(
            child: Text(
                'El módulo de credenciales todavía se está habilitando. Tus datos actuales siguen protegidos.',
                style: _font(height: 1.4))),
      ]));

  Widget _section(
          {required IconData icon,
          required String title,
          required String action,
          required VoidCallback? onAction,
          required List<Widget> children}) =>
      ProGlassCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icon, color: ProPalette.accent, size: 21),
          const SizedBox(width: 9),
          Expanded(
              child:
                  Text(title, style: _font(size: 17, weight: FontWeight.w800)))
        ]),
        const SizedBox(height: 12),
        ...children,
        const SizedBox(height: 12),
        OutlinedButton.icon(
            onPressed: _saving ? null : onAction,
            icon: const Icon(Icons.add_rounded, size: 19),
            label: Text(action),
            style: OutlinedButton.styleFrom(
                foregroundColor: ProPalette.accent,
                minimumSize: const Size(double.infinity, 46),
                side:
                    BorderSide(color: ProPalette.accent.withValues(alpha: .55)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13)))),
      ]));

  Widget _licenseCard(String jurisdiction, String number, String status) =>
      _card(jurisdiction, 'Matrícula $number', _status(status));
  Widget _trainingCard(Map<String, dynamic> item, {required bool sub}) {
    final year = (sub ? item['anio_formacion'] : item['anio_residencia'])
        ?.toString()
        .trim();
    final institution = item['institucion']?.toString().trim();
    final parent = sub ? _parentName(item['especialidad_id']) : null;
    final detail = [
      if (parent != null && parent.isNotEmpty) parent,
      _stateLabel(item['estado_formacion']),
      if (year != null && year.isNotEmpty) year,
      if (institution != null && institution.isNotEmpty) institution
    ].join(' · ');
    return _card(
        item['nombre']?.toString() ?? 'Sin nombre',
        detail,
        TextButton(
            onPressed: _saving ? null : () => _editTraining(item, sub: sub),
            child: const Text('Actualizar formación')));
  }

  String? _parentName(dynamic id) {
    for (final item in _specialties) {
      if ('${item['id']}' == '$id') return item['nombre']?.toString();
    }
    return null;
  }

  Widget _card(String title, String detail, Widget trailing) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(13, 12, 10, 12),
      decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .035),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: .08))),
      child: Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: _font(weight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(detail,
              style:
                  _font(color: ProPalette.textMuted, size: 12.2, height: 1.3))
        ])),
        const SizedBox(width: 8),
        Flexible(child: trailing)
      ]));
  Widget _status(String status) {
    final color = status == 'verificada'
        ? ProPalette.accent
        : status == 'rechazada'
            ? Colors.redAccent
            : Colors.amber;
    final label = status == 'verificada'
        ? 'Verificada'
        : status == 'rechazada'
            ? 'Revisión requerida'
            : status == 'no_requiere'
                ? 'Sin verificación'
                : 'Pendiente';
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .13),
            borderRadius: BorderRadius.circular(999)),
        child: Text(label,
            style: _font(color: color, size: 10.3, weight: FontWeight.w800)));
  }

  String _stateLabel(dynamic value) => switch (value?.toString()) {
        'residencia_en_curso' => 'Residencia en curso',
        'residencia_finalizada' => 'Residencia finalizada',
        'certificada' => 'Especialidad certificada',
        _ => 'Sin declarar'
      };
  Widget _empty(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Text(text, style: _font(color: ProPalette.textMuted, size: 13)));
}

class _LicenseDraft {
  final String jurisdiction, number;
  const _LicenseDraft(this.jurisdiction, this.number);
}

class _LicenseEditor extends StatefulWidget {
  const _LicenseEditor();
  @override
  State<_LicenseEditor> createState() => _LicenseEditorState();
}

class _LicenseEditorState extends State<_LicenseEditor> {
  final _jurisdiction = TextEditingController(text: 'Nacional');
  final _number = TextEditingController();
  @override
  void dispose() {
    _jurisdiction.dispose();
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _EditorScaffold(
      title: 'Agregar matrícula',
      button: 'Guardar matrícula',
      onSave: () {
        final j = _jurisdiction.text.trim(), n = _number.text.trim();
        if (j.isNotEmpty && n.isNotEmpty) {
          Navigator.pop(context, _LicenseDraft(j, n));
        }
      },
      child: Column(children: [
        _textField(_jurisdiction, 'Jurisdicción',
            hint: 'Nacional, CABA, Buenos Aires...'),
        const SizedBox(height: 16),
        _textField(_number, 'Número de matrícula')
      ]));
}

class _TrainingDraft {
  final String name, state, institution, registry;
  final String? year;
  const _TrainingDraft(
      {required this.name,
      required this.state,
      required this.year,
      required this.institution,
      required this.registry});
  Map<String, dynamic> createBody({dynamic parentId}) => {
        'nombre': name,
        'estado_formacion': state,
        if (parentId != null) 'especialidad_id': parentId,
        if (parentId == null)
          'anio_residencia': year
        else
          'anio_formacion': year,
        'institucion': institution,
        'registro_especifico': registry
      };
  Map<String, dynamic> updateBody(bool sub) => {
        'estado_formacion': state,
        if (sub) 'anio_formacion': year else 'anio_residencia': year,
        'institucion': institution
      };
}

class _TrainingEditor extends StatefulWidget {
  final String title, label;
  final String? parent, name, state, year, institution, registry;
  final bool lockName;
  const _TrainingEditor(
      {required this.title,
      required this.label,
      this.parent,
      this.name,
      this.state,
      this.year,
      this.institution,
      this.registry,
      this.lockName = false});
  @override
  State<_TrainingEditor> createState() => _TrainingEditorState();
}

class _TrainingEditorState extends State<_TrainingEditor> {
  static const _states = {
    'residencia_en_curso': 'Residencia en curso',
    'residencia_finalizada': 'Residencia finalizada',
    'certificada': 'Especialidad certificada'
  };
  static const _years = ['R1', 'R2', 'R3', 'R4', 'R5'];
  late String? _name, _year;
  late String _state;
  late TextEditingController _institution, _registry;
  @override
  void initState() {
    super.initState();
    _name = widget.name;
    _state = _states.containsKey(widget.state)
        ? widget.state!
        : 'residencia_en_curso';
    _year = widget.year;
    _institution = TextEditingController(text: widget.institution ?? '');
    _registry = TextEditingController(text: widget.registry ?? '');
  }

  @override
  void dispose() {
    _institution.dispose();
    _registry.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final selected = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: ProPalette.bgSurface,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const _SpecialtyPicker());
    if (selected != null && mounted) setState(() => _name = selected);
  }

  void _save() {
    if ((_name ?? '').trim().isEmpty) {
      _message(
          'Elegí una especialidad', 'Seleccioná una opción para continuar.');
      return;
    }
    if (_state == 'residencia_en_curso' && _year == null) {
      _message('Indicá el año de residencia', 'Elegí entre R1 y R5.');
      return;
    }
    Navigator.pop(
        context,
        _TrainingDraft(
            name: _name!.trim(),
            state: _state,
            year: _state == 'residencia_en_curso' ? _year : null,
            institution: _institution.text.trim(),
            registry: _registry.text.trim()));
  }

  void _message(String title, String message) => DocYaSnackbar.show(context,
      title: title, message: message, type: SnackType.error);
  @override
  Widget build(BuildContext context) => _EditorScaffold(
      title: widget.title,
      button: widget.lockName ? 'Guardar formación' : 'Guardar especialidad',
      onSave: _save,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (widget.parent != null) ...[
          Text(widget.parent!,
              style: _font(
                  color: ProPalette.accent, size: 13, weight: FontWeight.w700)),
          const SizedBox(height: 14)
        ],
        Text(widget.label,
            style: _font(
                color: ProPalette.textMuted,
                size: 12,
                weight: FontWeight.w700)),
        const SizedBox(height: 7),
        _selector(
            label: _name ?? 'Seleccionar ${widget.label.toLowerCase()}',
            enabled: !widget.lockName,
            onTap: _pick),
        const SizedBox(height: 20),
        Text('Estado de formación',
            style: _font(
                color: ProPalette.textMuted,
                size: 12,
                weight: FontWeight.w700)),
        const SizedBox(height: 7),
        DropdownButtonFormField<String>(
            initialValue: _state,
            isExpanded: true,
            dropdownColor: ProPalette.bgSurface,
            style: _font(),
            decoration: _decoration(),
            items: _states.entries
                .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
                .toList(),
            onChanged: (v) => setState(() {
                  _state = v ?? _state;
                  if (_state != 'residencia_en_curso') _year = null;
                })),
        if (_state == 'residencia_en_curso') ...[
          const SizedBox(height: 20),
          Text('Año de residencia',
              style: _font(
                  color: ProPalette.textMuted,
                  size: 12,
                  weight: FontWeight.w700)),
          const SizedBox(height: 7),
          DropdownButtonFormField<String>(
              initialValue: _year,
              hint: Text('Seleccionar año',
                  style: _font(color: ProPalette.textMuted)),
              isExpanded: true,
              dropdownColor: ProPalette.bgSurface,
              style: _font(),
              decoration: _decoration(),
              items: _years
                  .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                  .toList(),
              onChanged: (v) => setState(() => _year = v))
        ],
        const SizedBox(height: 20),
        _textField(_institution, 'Sede / institución'),
        if (!widget.lockName) ...[
          const SizedBox(height: 16),
          _textField(_registry, 'Matrícula / registro de especialidad',
              hint: 'Opcional')
        ],
      ]));
}

class _SpecialtyPicker extends StatefulWidget {
  const _SpecialtyPicker();
  @override
  State<_SpecialtyPicker> createState() => _SpecialtyPickerState();
}

class _SpecialtyPickerState extends State<_SpecialtyPicker> {
  static const _items = [
    'Alergología',
    'Cardiología',
    'Clínica médica',
    'Dermatología',
    'Endocrinología',
    'Gastroenterología',
    'Ginecología y obstetricia',
    'Medicina familiar',
    'Medicina interna',
    'Medicina general',
    'Neurología',
    'Oftalmología',
    'Oncología',
    'Otorrinolaringología',
    'Pediatría',
    'Psiquiatría',
    'Traumatología',
    'Urología'
  ];
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final matches = _items
        .where((v) => v.toLowerCase().contains(_query.toLowerCase().trim()))
        .toList();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 2, 20, keyboard + 18),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .72,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Seleccionar especialidad',
                style: _font(size: 19, weight: FontWeight.w800)),
            const SizedBox(height: 14),
            TextField(
                autofocus: false,
                onChanged: (v) => setState(() => _query = v),
                style: _font(),
                decoration: _decoration().copyWith(
                    hintText: 'Buscar especialidad',
                    hintStyle: _font(color: ProPalette.textMuted),
                    prefixIcon: const Icon(Icons.search_rounded))),
            const SizedBox(height: 10),
            Expanded(
                child: ListView.separated(
                    itemCount: matches.length,
                    separatorBuilder: (_, __) => Divider(
                        height: 1, color: Colors.white.withValues(alpha: .07)),
                    itemBuilder: (ctx, i) => ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 2),
                        title: Text(matches[i],
                            style: _font(weight: FontWeight.w600)),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.pop(context, matches[i])))),
          ]),
        ),
      ),
    );
  }
}

class _EditorScaffold extends StatelessWidget {
  final String title, button;
  final VoidCallback onSave;
  final Widget child;
  const _EditorScaffold(
      {required this.title,
      required this.button,
      required this.onSave,
      required this.child});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: ProPalette.bgBase,
      appBar: AppBar(
          backgroundColor: ProPalette.bgBase,
          foregroundColor: ProPalette.textMain,
          title: Text(title, style: _font(weight: FontWeight.w800))),
      body: SafeArea(
          top: false,
          child: Column(children: [
            Expanded(
                child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
                    child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 112),
                        child: child))),
            SafeArea(
                top: false,
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                    child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                            onPressed: onSave,
                            style: FilledButton.styleFrom(
                                backgroundColor: ProPalette.accent,
                                foregroundColor: ProPalette.bgBase,
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15))),
                            child: Text(button,
                                style: GoogleFonts.manrope(
                                    fontWeight: FontWeight.w800)))))),
          ])),
    );
  }
}

TextStyle _font(
        {Color? color, double? size, FontWeight? weight, double? height}) =>
    GoogleFonts.manrope(
        color: color ?? ProPalette.textMain,
        fontSize: size,
        fontWeight: weight,
        height: height);
InputDecoration _decoration() => InputDecoration(
      filled: true,
      fillColor: Colors.white.withValues(alpha: .025),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: .16))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: ProPalette.accent, width: 1.3)),
    );
Widget _textField(TextEditingController c, String label, {String? hint}) =>
    _KeyboardSafeTextField(controller: c, label: label, hint: hint);

class _KeyboardSafeTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  const _KeyboardSafeTextField(
      {required this.controller, required this.label, this.hint});

  @override
  State<_KeyboardSafeTextField> createState() => _KeyboardSafeTextFieldState();
}

class _KeyboardSafeTextFieldState extends State<_KeyboardSafeTextField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_keepVisible);
  }

  void _keepVisible() {
    if (!_focus.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Scrollable.ensureVisible(context,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            alignment: .28);
      }
    });
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_keepVisible)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
      focusNode: _focus,
      controller: widget.controller,
      style: _font(),
      scrollPadding: const EdgeInsets.only(bottom: 120),
      decoration: _decoration().copyWith(
          labelText: widget.label,
          hintText: widget.hint,
          labelStyle: _font(color: ProPalette.textMuted),
          hintStyle: _font(color: ProPalette.textMuted)));
}

Widget _selector(
        {required String label,
        required bool enabled,
        required VoidCallback onTap}) =>
    Material(
        color: Colors.transparent,
        child: InkWell(
            onTap: enabled ? onTap : null,
            borderRadius: BorderRadius.circular(13),
            child: Ink(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                decoration: BoxDecoration(
                    border:
                        Border.all(color: Colors.white.withValues(alpha: .16)),
                    borderRadius: BorderRadius.circular(13),
                    color: Colors.white.withValues(alpha: .025)),
                child: Row(children: [
                  Expanded(child: Text(label, style: _font())),
                  if (enabled) const Icon(Icons.expand_more_rounded)
                ]))));
