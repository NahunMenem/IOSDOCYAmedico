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
  static const _states = <String, String>{
    'no_declarado': 'Sin declarar',
    'residencia_en_curso': 'Residencia en curso',
    'residencia_finalizada': 'Residencia finalizada',
    'certificada': 'Especialidad certificada',
  };
  static const _specialties = <String>[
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
    'Urología',
  ];

  bool _loading = true;
  bool _saving = false;
  bool _migrationPending = false;
  bool _noSpecialty = false;
  Map<String, dynamic> _legacy = const {};
  List<Map<String, dynamic>> _licenses = const [];
  List<Map<String, dynamic>> _specialtiesData = const [];
  List<Map<String, dynamic>> _subspecialties = const [];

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
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final response = await http.get(
        Uri.parse('$API_URL/auth/medico/${widget.medicoId}/credenciales'),
        headers: await _headers(),
      );
      if (response.statusCode != 200) throw Exception(response.body);
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _legacy = Map<String, dynamic>.from(data['legacy'] ?? const {});
        _licenses = _maps(data['matriculas']);
        _specialtiesData = _maps(data['especialidades']);
        _subspecialties = _maps(data['subespecialidades']);
        _migrationPending = data['migration_pending'] == true;
        _noSpecialty = data['declara_sin_especialidad'] == true;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(
        context,
        title: 'No pudimos cargar tus credenciales',
        message: 'Probá nuevamente en unos minutos.',
        type: SnackType.error,
      );
    }
  }

  List<Map<String, dynamic>> _maps(dynamic value) =>
      (value as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

  Future<bool> _send(
      String method, String path, Map<String, dynamic> body) async {
    setState(() => _saving = true);
    try {
      final request = http.Request(method, Uri.parse('$API_URL$path'))
        ..headers.addAll(await _headers())
        ..body = jsonEncode(body);
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final decoded = jsonDecode(response.body);
        throw Exception(decoded is Map ? decoded['detail'] : response.body);
      }
      await _load();
      return true;
    } catch (error) {
      if (mounted) {
        DocYaSnackbar.show(
          context,
          title: 'No se pudo guardar',
          message: error.toString().replaceFirst('Exception: ', ''),
          type: SnackType.error,
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addLicense() async {
    final jurisdiction = TextEditingController(text: 'Nacional');
    final number = TextEditingController();
    final accepted = await _showFormDialog(
      title: 'Agregar matrícula',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _textField(jurisdiction, 'Jurisdicción',
              hint: 'Nacional, CABA, Buenos Aires...'),
          const SizedBox(height: 12),
          _textField(number, 'Número de matrícula'),
        ],
      ),
      onSave: () => _send(
        'POST',
        '/auth/medico/${widget.medicoId}/credenciales/matriculas',
        {'jurisdiccion': jurisdiction.text, 'numero': number.text},
      ),
    );
    jurisdiction.dispose();
    number.dispose();
    if (accepted && mounted) _success('Matrícula enviada a revisión');
  }

  Future<void> _addSpecialty({Map<String, dynamic>? parent}) async {
    String selected = _specialties.first;
    String state = 'no_declarado';
    String? year;
    final institution = TextEditingController();
    final registry = TextEditingController();
    final accepted = await _showStatefulFormDialog(
      title:
          parent == null ? 'Agregar especialidad' : 'Agregar subespecialidad',
      builder: (setDialogState) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<String>(
            value: selected,
            dropdownColor: ProPalette.bgSurface,
            decoration: _inputDecoration(
                parent == null ? 'Especialidad' : 'Subespecialidad'),
            items: _specialties
                .map((item) => DropdownMenuItem(value: item, child: Text(item)))
                .toList(),
            onChanged: (value) =>
                setDialogState(() => selected = value ?? selected),
          ),
          const SizedBox(height: 12),
          _trainingFields(
            state: state,
            year: year,
            institution: institution,
            registry: registry,
            onState: (value) => setDialogState(() {
              state = value;
              if (state != 'residencia_en_curso') year = null;
            }),
            onYear: (value) => setDialogState(() => year = value),
          ),
        ],
      ),
      onSave: () => _send(
        'POST',
        parent == null
            ? '/auth/medico/${widget.medicoId}/credenciales/especialidades'
            : '/auth/medico/${widget.medicoId}/credenciales/subespecialidades',
        parent == null
            ? {
                'nombre': selected,
                'estado_formacion': state,
                'anio_residencia': year,
                'institucion': institution.text,
                'registro_especifico': registry.text,
              }
            : {
                'especialidad_id': parent['id'],
                'nombre': selected,
                'estado_formacion': state,
                'anio_formacion': year,
                'institucion': institution.text,
                'registro_especifico': registry.text,
              },
      ),
    );
    institution.dispose();
    registry.dispose();
    if (accepted && mounted) _success('Formación guardada');
  }

  Future<void> _editTraining(Map<String, dynamic> item,
      {required bool sub}) async {
    String state = item['estado_formacion']?.toString() ?? 'no_declarado';
    String? year =
        (sub ? item['anio_formacion'] : item['anio_residencia'])?.toString();
    final institution =
        TextEditingController(text: item['institucion']?.toString() ?? '');
    final accepted = await _showStatefulFormDialog(
      title: 'Actualizar formación',
      builder: (setDialogState) => _trainingFields(
        state: state,
        year: year,
        institution: institution,
        onState: (value) => setDialogState(() {
          state = value;
          if (state != 'residencia_en_curso') year = null;
        }),
        onYear: (value) => setDialogState(() => year = value),
      ),
      onSave: () => _send(
        'PUT',
        '/auth/medico/${widget.medicoId}/credenciales/${sub ? 'subespecialidades' : 'especialidades'}/${item['id']}',
        {
          'estado_formacion': state,
          'anio_formacion': year,
          'institucion': institution.text,
        },
      ),
    );
    institution.dispose();
    if (accepted && mounted) _success('Formación actualizada');
  }

  Future<void> _setNoSpecialty(bool value) async {
    if (_migrationPending) return;
    final saved = await _send(
      'PUT',
      '/auth/medico/${widget.medicoId}/credenciales/perfil',
      {'declara_sin_especialidad': value},
    );
    if (saved && mounted)
      _success(value
          ? 'Marcaste que no tenés especialidad'
          : 'Actualizamos tu declaración');
  }

  void _success(String message) => DocYaSnackbar.show(
        context,
        title: 'Listo',
        message: message,
        type: SnackType.success,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ProPalette.bgBase,
      appBar: AppBar(
        backgroundColor: ProPalette.bgBase,
        foregroundColor: ProPalette.textMain,
        elevation: 0,
        title: Text('Mi perfil profesional',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800)),
      ),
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
                  Text('Tu formación, clara y actualizada.',
                      style: GoogleFonts.manrope(
                          color: ProPalette.textMain,
                          fontSize: 24,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(
                      'Tu matrícula actual sigue siendo la utilizada en documentos médicos.',
                      style: GoogleFonts.manrope(
                          color: ProPalette.textMuted,
                          fontSize: 13.5,
                          height: 1.4)),
                  const SizedBox(height: 18),
                  if (_migrationPending)
                    _pendingMigrationCard()
                  else ...[
                    _section(
                      icon: PhosphorIconsRegular.identificationCard,
                      title: 'Matrículas profesionales',
                      subtitle:
                          'No se pueden editar ni eliminar. Para corregir una, contactá a soporte.',
                      action: 'Agregar matrícula',
                      onAction: _addLicense,
                      children: [
                        if (_licenses.isEmpty &&
                            (_legacy['matricula']?.toString().isNotEmpty ??
                                false))
                          _legacyLicense(),
                        ..._licenses.map(_licenseCard),
                        if (_licenses.isEmpty &&
                            !(_legacy['matricula']?.toString().isNotEmpty ??
                                false))
                          _empty('Aún no registraste matrículas.'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _section(
                      icon: PhosphorIconsRegular.stethoscope,
                      title: 'Especialidades médicas',
                      subtitle:
                          'Podés registrar más de una. La certificación se revisa por separado.',
                      action: 'Agregar especialidad',
                      onAction: _addSpecialty,
                      children: [
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: _noSpecialty,
                          activeColor: ProPalette.accent,
                          onChanged: _saving ? null : _setNoSpecialty,
                          title: Text('No tengo especialidad',
                              style: GoogleFonts.manrope(
                                  color: ProPalette.textMain,
                                  fontWeight: FontWeight.w700)),
                          subtitle: Text(
                              'No te clasificaremos como medicina general ni clínica.',
                              style: GoogleFonts.manrope(
                                  color: ProPalette.textMuted, fontSize: 12)),
                        ),
                        if (_specialtiesData.isEmpty &&
                            !_noSpecialty &&
                            (_legacy['especialidad']?.toString().isNotEmpty ??
                                false))
                          _legacySpecialty(),
                        ..._specialtiesData
                            .map((item) => _trainingCard(item, sub: false)),
                        if (_specialtiesData.isEmpty && _noSpecialty)
                          _empty('Declaraste que no tenés especialidad.'),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _section(
                      icon: PhosphorIconsRegular.treeStructure,
                      title: 'Subespecialidades médicas',
                      subtitle:
                          'Deben estar asociadas a una especialidad principal.',
                      action: _specialtiesData.isEmpty
                          ? null
                          : 'Agregar subespecialidad',
                      onAction: _specialtiesData.isEmpty
                          ? null
                          : () => _pickParentSpecialty(),
                      children: [
                        if (_specialtiesData.isEmpty)
                          _empty('Agregá primero una especialidad principal.'),
                        ..._subspecialties
                            .map((item) => _trainingCard(item, sub: true)),
                      ],
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _pendingMigrationCard() => ProGlassCard(
        child: Row(children: [
          const Icon(Icons.schedule_rounded, color: Colors.amber),
          const SizedBox(width: 12),
          Expanded(
              child: Text(
                  'Tus datos actuales están protegidos. El módulo de credenciales estará disponible cuando DocYa habilite la actualización.',
                  style: GoogleFonts.manrope(
                      color: ProPalette.textMain, height: 1.4))),
        ]),
      );

  Widget _section(
          {required IconData icon,
          required String title,
          required String subtitle,
          String? action,
          VoidCallback? onAction,
          required List<Widget> children}) =>
      ProGlassCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: ProPalette.accent),
            const SizedBox(width: 10),
            Expanded(
                child: Text(title,
                    style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)))
          ]),
          const SizedBox(height: 6),
          Text(subtitle,
              style: GoogleFonts.manrope(
                  color: ProPalette.textMuted, fontSize: 12.3, height: 1.35)),
          const SizedBox(height: 12),
          ...children,
          if (action != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
                onPressed: _saving ? null : onAction,
                icon: const Icon(Icons.add_rounded),
                label: Text(action)),
          ],
        ]),
      );

  Widget _licenseCard(Map<String, dynamic> item) => _credentialCard(
        title: '${item['jurisdiccion']} · ${item['numero']}',
        detail: 'Verificación: ${_verification(item['estado_verificacion'])}',
        status: item['estado_verificacion']?.toString() ?? 'pendiente_revision',
      );

  Widget _legacyLicense() => _credentialCard(
        title: 'Nacional · ${_legacy['matricula']}',
        detail: 'Matrícula histórica utilizada en documentos',
        status: _legacy['matricula_validada'] == true
            ? 'verificada'
            : 'pendiente_revision',
      );

  Widget _legacySpecialty() => _credentialCard(
        title: _legacy['especialidad'].toString(),
        detail:
            'Dato histórico. Completá su estado de formación si corresponde.',
        status: 'pendiente_revision',
      );

  Widget _trainingCard(Map<String, dynamic> item, {required bool sub}) {
    final year =
        (sub ? item['anio_formacion'] : item['anio_residencia'])?.toString();
    final relation = sub ? _specialtyName(item['especialidad_id']) : null;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: _credentialCard(
        title: item['nombre']?.toString() ?? 'Sin nombre',
        detail: [
          if (relation != null) relation,
          _states[item['estado_formacion']] ?? 'Sin declarar',
          if (year != null && year.isNotEmpty) year,
          if ((item['institucion']?.toString() ?? '').isNotEmpty)
            item['institucion'].toString(),
        ].join(' · '),
        status: item['estado_verificacion']?.toString() ?? 'pendiente_revision',
        trailing: IconButton(
            icon: const Icon(Icons.edit_outlined),
            color: ProPalette.accent,
            tooltip: 'Actualizar formación',
            onPressed: _saving ? null : () => _editTraining(item, sub: sub)),
      ),
    );
  }

  String? _specialtyName(dynamic id) {
    for (final specialty in _specialtiesData) {
      if ('${specialty['id']}' == '$id') return specialty['nombre']?.toString();
    }
    return null;
  }

  Widget _credentialCard(
          {required String title,
          required String detail,
          required String status,
          Widget? trailing}) =>
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(.035),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withOpacity(.08))),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: GoogleFonts.manrope(
                        color: ProPalette.textMain,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 3),
                Text(detail,
                    style: GoogleFonts.manrope(
                        color: ProPalette.textMuted,
                        fontSize: 12,
                        height: 1.35)),
              ])),
          const SizedBox(width: 8),
          if (trailing != null) trailing else _status(status),
        ]),
      );

  Widget _status(String status) {
    final verified = status == 'verificada';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
          color:
              (verified ? ProPalette.secondary : Colors.amber).withOpacity(.13),
          borderRadius: BorderRadius.circular(999)),
      child: Text(_verification(status),
          style: GoogleFonts.manrope(
              color: verified ? ProPalette.accent : Colors.amber,
              fontSize: 10.5,
              fontWeight: FontWeight.w800)),
    );
  }

  String _verification(dynamic status) => switch (status?.toString()) {
        'verificada' => 'Verificada',
        'rechazada' => 'Revisión requerida',
        'no_requiere' => 'Sin verificación',
        _ => 'Pendiente de revisión',
      };

  Widget _empty(String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text,
          style: GoogleFonts.manrope(
              color: ProPalette.textMuted, fontSize: 12.5)));

  InputDecoration _inputDecoration(String label) => InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.manrope(color: ProPalette.textMuted),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withOpacity(.15))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: ProPalette.accent)));
  Widget _textField(TextEditingController controller, String label,
          {String? hint}) =>
      TextField(
          controller: controller,
          style: GoogleFonts.manrope(color: ProPalette.textMain),
          decoration: _inputDecoration(label).copyWith(
              hintText: hint,
              hintStyle: GoogleFonts.manrope(color: ProPalette.textMuted)));

  Widget _trainingFields(
          {required String state,
          required String? year,
          required TextEditingController institution,
          TextEditingController? registry,
          required ValueChanged<String> onState,
          required ValueChanged<String?> onYear}) =>
      Column(children: [
        DropdownButtonFormField<String>(
            value: state,
            dropdownColor: ProPalette.bgSurface,
            decoration: _inputDecoration('Estado de formación'),
            items: _states.entries
                .map((entry) => DropdownMenuItem(
                    value: entry.key, child: Text(entry.value)))
                .toList(),
            onChanged: (value) => onState(value ?? state)),
        if (state == 'residencia_en_curso') ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
              value: year,
              dropdownColor: ProPalette.bgSurface,
              decoration: _inputDecoration('Año de residencia'),
              items: _ANIOS
                  .map((item) =>
                      DropdownMenuItem(value: item, child: Text(item)))
                  .toList(),
              onChanged: onYear),
        ],
        const SizedBox(height: 12),
        _textField(institution, 'Sede o institución'),
        if (registry != null) ...[
          const SizedBox(height: 12),
          _textField(registry, 'Matrícula o registro específico (opcional)')
        ],
      ]);
  static const _ANIOS = ['R1', 'R2', 'R3', 'R4', 'R5'];

  Future<bool> _showFormDialog(
          {required String title,
          required Widget child,
          required Future<bool> Function() onSave}) async =>
      _showStatefulFormDialog(
          title: title, builder: (_) => child, onSave: onSave);
  Future<bool> _showStatefulFormDialog(
      {required String title,
      required Widget Function(StateSetter) builder,
      required Future<bool> Function() onSave}) async {
    final result = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                    backgroundColor: ProPalette.bgSurface,
                    title: Text(title,
                        style: GoogleFonts.manrope(
                            color: ProPalette.textMain,
                            fontWeight: FontWeight.w800)),
                    content:
                        SingleChildScrollView(child: builder(setDialogState)),
                    actions: [
                      TextButton(
                          onPressed: _saving
                              ? null
                              : () => Navigator.pop(context, false),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: _saving
                              ? null
                              : () async {
                                  if (await onSave() && context.mounted)
                                    Navigator.pop(context, true);
                                },
                          child: Text(_saving ? 'Guardando...' : 'Guardar'))
                    ])));
    return result == true;
  }

  Future<void> _pickParentSpecialty() async {
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        backgroundColor: ProPalette.bgSurface,
        builder: (context) => SafeArea(
            child: ListView(
                shrinkWrap: true,
                children: _specialtiesData
                    .map((item) => ListTile(
                        title: Text(item['nombre'].toString(),
                            style: GoogleFonts.manrope(
                                color: ProPalette.textMain)),
                        onTap: () => Navigator.pop(context, item)))
                    .toList())));
    if (selected != null && mounted) _addSpecialty(parent: selected);
  }
}
