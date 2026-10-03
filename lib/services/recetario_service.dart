import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';

class RecetarioPacientePerfil {
  final String pacienteUuid;
  final String nombre;
  final String apellido;
  final String tipoDocumento;
  final String nroDocumento;
  final String sexo;
  final String? fechaNacimiento;
  final String? telefono;
  final String? email;
  final String? obraSocial;
  final String? plan;
  final String? nroCredencial;
  final String? pais;

  const RecetarioPacientePerfil({
    required this.pacienteUuid,
    required this.nombre,
    required this.apellido,
    required this.tipoDocumento,
    required this.nroDocumento,
    required this.sexo,
    this.fechaNacimiento,
    this.telefono,
    this.email,
    this.obraSocial,
    this.plan,
    this.nroCredencial,
    this.pais,
  });

  Map<String, dynamic> toPayload() {
    return {
      'nombre': nombre,
      'apellido': apellido,
      'tipo_documento': tipoDocumento,
      'nro_documento': nroDocumento,
      'sexo': sexo,
      'fecha_nacimiento': fechaNacimiento,
      'telefono': telefono,
      'email': email,
      'obra_social': obraSocial,
      'plan': plan,
      'nro_credencial': nroCredencial,
      'pais': pais,
      'paciente_uuid': pacienteUuid,
    };
  }
}

class RecetarioDocumentoEmitido {
  final int id;
  final String htmlUrl;

  const RecetarioDocumentoEmitido({
    required this.id,
    required this.htmlUrl,
  });
}

class RecetarioMedicoPerfil {
  final int id;
  final String fullName;
  final String? matricula;
  final bool matriculaValidada;

  const RecetarioMedicoPerfil({
    required this.id,
    required this.fullName,
    this.matricula,
    required this.matriculaValidada,
  });

  factory RecetarioMedicoPerfil.fromJson(Map<String, dynamic> json) {
    return RecetarioMedicoPerfil(
      id: int.tryParse((json['id'] ?? json['medico_id']).toString()) ?? 0,
      fullName: (json['full_name'] ?? 'Profesional DocYa').toString(),
      matricula: (json['matricula'] ?? '').toString().trim().isEmpty
          ? null
          : json['matricula'].toString().trim(),
      matriculaValidada: json['matricula_validada'] == true,
    );
  }
}

class RecetarioPaciente {
  final int id;
  final String nombre;
  final String apellido;
  final String tipoDocumento;
  final String nroDocumento;
  final String sexo;
  final String? fechaNacimiento;
  final String? telefono;
  final String? email;
  final String? obraSocial;
  final String? plan;
  final String? nroCredencial;
  final String? cuil;
  final String? observaciones;
  final String? pacienteUuid;
  final String? pais;

  const RecetarioPaciente({
    required this.id,
    required this.nombre,
    required this.apellido,
    required this.tipoDocumento,
    required this.nroDocumento,
    required this.sexo,
    this.fechaNacimiento,
    this.telefono,
    this.email,
    this.obraSocial,
    this.plan,
    this.nroCredencial,
    this.cuil,
    this.observaciones,
    this.pacienteUuid,
    this.pais,
  });

  String get fullName => [nombre, apellido]
      .where((part) => part.trim().isNotEmpty)
      .join(' ')
      .trim();

  String get shortDocument => '$tipoDocumento $nroDocumento'.trim();

  factory RecetarioPaciente.fromJson(Map<String, dynamic> json) {
    String? clean(dynamic value) {
      final raw = (value ?? '').toString().trim();
      return raw.isEmpty ? null : raw;
    }

    return RecetarioPaciente(
      id: int.tryParse(json['id'].toString()) ?? 0,
      nombre: (json['nombre'] ?? '').toString().trim(),
      apellido: (json['apellido'] ?? '').toString().trim(),
      tipoDocumento: (json['tipo_documento'] ?? 'DNI').toString().trim(),
      nroDocumento: (json['nro_documento'] ?? '').toString().trim(),
      sexo: (json['sexo'] ?? 'X').toString().trim(),
      fechaNacimiento: clean(json['fecha_nacimiento']),
      telefono: clean(json['telefono']),
      email: clean(json['email']),
      obraSocial: clean(json['obra_social']),
      plan: clean(json['plan']),
      nroCredencial: clean(json['nro_credencial']),
      cuil: clean(json['cuil']),
      observaciones: clean(json['observaciones']),
      pacienteUuid: clean(json['paciente_uuid']),
      pais: clean(json['pais']),
    );
  }
}

class RecetarioRecetaResumen {
  final int id;
  final String uuid;
  final String estado;
  final String? diagnostico;
  final String? fecha;
  final String paciente;
  final String documento;
  final String? htmlUrl;
  final String? pdfUrl;
  final String? cuir;

  const RecetarioRecetaResumen({
    required this.id,
    required this.uuid,
    required this.estado,
    this.diagnostico,
    this.fecha,
    required this.paciente,
    required this.documento,
    this.htmlUrl,
    this.pdfUrl,
    this.cuir,
  });

  factory RecetarioRecetaResumen.fromJson(Map<String, dynamic> json) {
    String? clean(dynamic value) {
      final raw = (value ?? '').toString().trim();
      return raw.isEmpty ? null : raw;
    }

    return RecetarioRecetaResumen(
      id: int.tryParse(json['id'].toString()) ?? 0,
      uuid: (json['uuid'] ?? '').toString(),
      estado: (json['estado'] ?? 'valida').toString(),
      diagnostico: clean(json['diagnostico']),
      fecha: clean(json['fecha']),
      paciente: (json['paciente'] ?? 'Paciente').toString(),
      documento: (json['documento'] ?? '-').toString(),
      htmlUrl: clean(json['url_html']),
      pdfUrl: clean(json['pdf_url']),
      cuir: clean(json['cuir']),
    );
  }
}

class RecetarioCertificadoResumen {
  final int id;
  final String tipoCertificado;
  final String tipoLabel;
  final String? diagnostico;
  final int? reposoDias;
  final String? fecha;
  final String paciente;
  final String documento;

  const RecetarioCertificadoResumen({
    required this.id,
    required this.tipoCertificado,
    required this.tipoLabel,
    this.diagnostico,
    this.reposoDias,
    this.fecha,
    required this.paciente,
    required this.documento,
  });

  factory RecetarioCertificadoResumen.fromJson(Map<String, dynamic> json) {
    String? clean(dynamic value) {
      final raw = (value ?? '').toString().trim();
      return raw.isEmpty ? null : raw;
    }

    return RecetarioCertificadoResumen(
      id: int.tryParse(json['id'].toString()) ?? 0,
      tipoCertificado: (json['tipo_certificado'] ?? '').toString(),
      tipoLabel: (json['tipo_label'] ?? 'Certificado').toString(),
      diagnostico: clean(json['diagnostico']),
      reposoDias: json['reposo_dias'] == null
          ? null
          : int.tryParse(json['reposo_dias'].toString()),
      fecha: clean(json['fecha']),
      paciente: (json['paciente'] ?? 'Paciente').toString(),
      documento: (json['documento'] ?? '-').toString(),
    );
  }
}

class RecetarioEstudioOrden {
  final String nombre;
  final String? obs;

  const RecetarioEstudioOrden({
    required this.nombre,
    this.obs,
  });

  Map<String, dynamic> toJson() => {
        'nombre': nombre,
        'obs': obs == null || obs!.trim().isEmpty ? null : obs!.trim(),
      };
}

class RecetarioOrdenResumen {
  final int id;
  final String uuid;
  final String? cuir;
  final String tipoOrden;
  final String tipoLabel;
  final String? diagnostico;
  final String prioridad;
  final String estado;
  final String? fecha;
  final String paciente;
  final String documento;

  const RecetarioOrdenResumen({
    required this.id,
    required this.uuid,
    this.cuir,
    required this.tipoOrden,
    required this.tipoLabel,
    this.diagnostico,
    required this.prioridad,
    required this.estado,
    this.fecha,
    required this.paciente,
    required this.documento,
  });

  factory RecetarioOrdenResumen.fromJson(Map<String, dynamic> json) {
    String? clean(dynamic value) {
      final raw = (value ?? '').toString().trim();
      return raw.isEmpty ? null : raw;
    }

    return RecetarioOrdenResumen(
      id: int.tryParse(json['id'].toString()) ?? 0,
      uuid: (json['uuid'] ?? '').toString(),
      cuir: clean(json['cuir']),
      tipoOrden: (json['tipo_orden'] ?? '').toString(),
      tipoLabel: (json['tipo_label'] ?? 'Orden medica').toString(),
      diagnostico: clean(json['diagnostico']),
      prioridad: (json['prioridad'] ?? 'Normal').toString(),
      estado: (json['estado'] ?? 'valida').toString(),
      fecha: clean(json['fecha']),
      paciente: (json['paciente'] ?? 'Paciente').toString(),
      documento: (json['documento'] ?? '-').toString(),
    );
  }
}

class RecetarioMedicamento {
  final int id;
  final String nombreComercial;
  final String principioActivo;
  final String? regNo;
  final String? nombreProducto;
  final String? nombreDroga;
  final String? forma;
  final String? concentracion;
  final String? laboratorio;
  final String? presentacion;
  final bool requiereReceta;
  final String? categoria;
  final List<String> alertas;
  final String? codigoAlfabeta;
  final bool requiereDuplicado;
  final bool hiv;
  final bool psicofarmaco;
  final bool estupefaciente;
  final bool ventaControlada;
  final bool tieneCobertura;
  final bool requiereAprobacion;
  final double? descuento;
  final double? pvpPami;
  final double? coberturaPct;
  final double? importeAfiliado;

  const RecetarioMedicamento({
    required this.id,
    required this.nombreComercial,
    required this.principioActivo,
    this.regNo,
    this.nombreProducto,
    this.nombreDroga,
    this.forma,
    this.concentracion,
    this.laboratorio,
    this.presentacion,
    required this.requiereReceta,
    this.categoria,
    this.alertas = const [],
    this.codigoAlfabeta,
    this.requiereDuplicado = false,
    this.hiv = false,
    this.psicofarmaco = false,
    this.estupefaciente = false,
    this.ventaControlada = false,
    this.tieneCobertura = false,
    this.requiereAprobacion = false,
    this.descuento,
    this.pvpPami,
    this.coberturaPct,
    this.importeAfiliado,
  });

  factory RecetarioMedicamento.fromJson(Map<String, dynamic> json) {
    double? parseNumber(dynamic value) {
      if (value == null) return null;
      if (value is num) return value.toDouble();
      return double.tryParse(value.toString().replaceAll(',', '.'));
    }

    final regNo =
        (json['regNo'] ?? json['codigo_alfabeta'] ?? '').toString().trim();
    final nombreProducto =
        (json['nombreProducto'] ?? json['nombre_comercial'] ?? '')
            .toString()
            .trim();
    final nombreDroga =
        (json['nombreDroga'] ?? json['principio_activo_str'] ?? '')
            .toString()
            .trim();
    final alertas = <String>[
      if (json['psicofarmaco'] == true) 'Psicofarmaco',
      if (json['estupefaciente'] == true) 'Estupefaciente',
      if (json['ventaControlada'] == true) 'Venta controlada',
      if (json['hiv'] == true) 'HIV',
      if (json['requiereDuplicado'] == true) 'Requiere duplicado',
      ...((json['alertas'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())),
    ].where((item) => item.trim().isNotEmpty).toList();

    return RecetarioMedicamento(
      id: int.tryParse((json['id'] ?? regNo).toString()) ?? 0,
      nombreComercial: nombreProducto,
      principioActivo: nombreDroga,
      regNo: regNo.isEmpty ? null : regNo,
      nombreProducto: nombreProducto.isEmpty ? null : nombreProducto,
      nombreDroga: nombreDroga.isEmpty ? null : nombreDroga,
      forma: (json['forma'] ?? '').toString().trim().isEmpty
          ? null
          : json['forma'].toString().trim(),
      concentracion: (json['concentracion'] ?? '').toString().trim().isEmpty
          ? null
          : json['concentracion'].toString().trim(),
      laboratorio: (json['laboratorio'] ?? '').toString().trim().isEmpty
          ? null
          : json['laboratorio'].toString().trim(),
      presentacion: (json['presentacion'] ?? '').toString().trim().isEmpty
          ? null
          : json['presentacion'].toString().trim(),
      requiereReceta: json['requiere_receta'] == true,
      categoria: (json['categoria'] ?? '').toString().trim().isEmpty
          ? null
          : json['categoria'].toString().trim(),
      alertas: alertas,
      codigoAlfabeta: (json['codigo_alfabeta'] ?? '').toString().trim().isEmpty
          ? null
          : json['codigo_alfabeta'].toString().trim(),
      requiereDuplicado: json['requiereDuplicado'] == true,
      hiv: json['hiv'] == true,
      psicofarmaco: json['psicofarmaco'] == true,
      estupefaciente: json['estupefaciente'] == true,
      ventaControlada: json['ventaControlada'] == true,
      tieneCobertura: json['tieneCobertura'] == true,
      requiereAprobacion: json['requiereAprobacion'] == true,
      descuento: parseNumber(json['descuento']),
      pvpPami: parseNumber(json['pvp_pami']),
      coberturaPct: parseNumber(json['cobertura_pct']),
      importeAfiliado: parseNumber(json['importe_afiliado']),
    );
  }
}

class RecetarioDiagnostico {
  final int id;
  final String codigo;
  final String descripcion;

  const RecetarioDiagnostico({
    required this.id,
    required this.codigo,
    required this.descripcion,
  });

  String get display => [codigo, descripcion]
      .where((part) => part.trim().isNotEmpty)
      .join(' - ')
      .trim();

  factory RecetarioDiagnostico.fromJson(Map<String, dynamic> json) {
    return RecetarioDiagnostico(
      id: int.tryParse(json['iddiagnostico'].toString()) ?? 0,
      codigo: (json['coddiagnostico'] ?? '').toString().trim(),
      descripcion: (json['descdiagnostico'] ?? '').toString().trim(),
    );
  }
}

class RecetarioService {
  RecetarioService._();

  static final RecetarioService instance = RecetarioService._();

  Future<String> _getMedicoToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = (prefs.getString('auth_token_medico') ?? '').trim();
    if (token.isEmpty) {
      throw Exception(
          'Tu sesión venció. Iniciá sesión nuevamente en DocYa Pro.');
    }
    return token;
  }

  Map<String, String> _headers(String token) {
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  int? _rctaFinanciadorId(String obraSocial) {
    final normalized = obraSocial.trim().toLowerCase();
    if (normalized.contains('osde')) return 28;
    if (normalized.contains('accord')) return 96;
    if (normalized.contains('luis pasteur') || normalized.contains('pasteur')) {
      return 9;
    }
    return null;
  }

  Future<String> recetaHtmlUrl(int recetaId) async {
    final token = await _getMedicoToken();
    return _buildHtmlUrlWithToken(
        '$API_URL/recetario/recetas/$recetaId/html', token);
  }

  Future<List<RecetarioMedicamento>> buscarMedicamentos(String query) async {
    final cleaned = query.trim();
    if (cleaned.length < 2) return const [];
    final token = await _getMedicoToken();

    final response = await http.get(
      Uri.parse(
        '$API_URL/recetario/rcta/medicamentos?q=${Uri.encodeQueryComponent(cleaned)}',
      ),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(
        body['detail'] ?? body['mensaje'] ?? 'No se pudo consultar RCTA.',
      );
    }

    final responseData = body['response'];
    final medicamentos = responseData is Map<String, dynamic>
        ? responseData['medicamentos']
        : body['medicamentos'];

    return ((medicamentos as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)))
        .map(RecetarioMedicamento.fromJson)
        .where((item) => item.nombreComercial.isNotEmpty)).toList();
  }

  Future<List<RecetarioDiagnostico>> buscarDiagnosticos(String query) async {
    final cleaned = query.trim();
    if (cleaned.length < 3) return const [];
    final token = await _getMedicoToken();

    final response = await http.get(
      Uri.parse(
        '$API_URL/recetario/rcta/diagnosticos?text=${Uri.encodeQueryComponent(cleaned)}',
      ),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(
        body['detail'] ?? body['mensaje'] ?? 'No se pudo buscar diagnosticos.',
      );
    }

    final responseData = body['response'];
    final diagnosticos = responseData is Map<String, dynamic>
        ? responseData['diagnosticos']
        : body['diagnosticos'];

    return ((diagnosticos as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)))
        .map(RecetarioDiagnostico.fromJson)
        .where((item) => item.display.isNotEmpty)).toList();
  }

  Future<RecetarioMedicoPerfil> obtenerPerfilMedico(String medicoId) async {
    final token = await _getMedicoToken();
    final response = await http.get(
      Uri.parse('$API_URL/auth/medico/$medicoId'),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo cargar el perfil medico.');
    }
    return RecetarioMedicoPerfil.fromJson(body);
  }

  Future<List<RecetarioPaciente>> listarPacientes({String? query}) async {
    final token = await _getMedicoToken();
    final url = query != null && query.trim().isNotEmpty
        ? '$API_URL/recetario/pacientes?q=${Uri.encodeQueryComponent(query.trim())}'
        : '$API_URL/recetario/pacientes';

    final response = await http.get(
      Uri.parse(url),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo listar pacientes.');
    }

    return ((body['pacientes'] as List<dynamic>? ?? const []))
        .whereType<Map>()
        .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)))
        .map(RecetarioPaciente.fromJson)
        .toList();
  }

  Future<int> totalPacientes() async {
    final token = await _getMedicoToken();
    final response = await http.get(
      Uri.parse('$API_URL/recetario/pacientes'),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo contar pacientes.');
    }
    return int.tryParse((body['total'] ?? 0).toString()) ?? 0;
  }

  Future<RecetarioPaciente> crearPaciente({
    required String nombre,
    required String apellido,
    required String tipoDocumento,
    required String nroDocumento,
    required String sexo,
    String? fechaNacimiento,
    String? telefono,
    String? email,
    String? obraSocial,
    String? plan,
    String? nroCredencial,
    String? cuil,
    String? observaciones,
    String? pais,
  }) async {
    final token = await _getMedicoToken();
    final response = await http.post(
      Uri.parse('$API_URL/recetario/pacientes'),
      headers: _headers(token),
      body: jsonEncode({
        'nombre': nombre,
        'apellido': apellido,
        'tipo_documento': tipoDocumento,
        'nro_documento': nroDocumento,
        'sexo': sexo,
        'fecha_nacimiento': fechaNacimiento,
        'telefono': telefono,
        'email': email,
        'obra_social': obraSocial,
        'plan': plan,
        'nro_credencial': nroCredencial,
        'cuil': cuil,
        'observaciones': observaciones,
        'pais': pais,
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(body['detail'] ?? 'No se pudo crear el paciente.');
    }

    final pacientes = await listarPacientes(query: nroDocumento);
    final creado =
        pacientes.where((p) => p.nroDocumento == nroDocumento).toList();
    if (creado.isNotEmpty) return creado.first;

    return RecetarioPaciente(
      id: int.tryParse(body['paciente_id'].toString()) ?? 0,
      nombre: nombre,
      apellido: apellido,
      tipoDocumento: tipoDocumento,
      nroDocumento: nroDocumento,
      sexo: sexo,
      fechaNacimiento: fechaNacimiento,
      telefono: telefono,
      email: email,
      obraSocial: obraSocial,
      plan: plan,
      nroCredencial: nroCredencial,
      cuil: cuil,
      observaciones: observaciones,
      pais: pais,
    );
  }

  Future<RecetarioPaciente> actualizarPaciente({
    required int id,
    required String nombre,
    required String apellido,
    required String tipoDocumento,
    required String nroDocumento,
    required String sexo,
    String? fechaNacimiento,
    String? telefono,
    String? email,
    String? obraSocial,
    String? plan,
    String? nroCredencial,
    String? cuil,
    String? observaciones,
    String? pacienteUuid,
    String? pais,
  }) async {
    final token = await _getMedicoToken();
    final response = await http.put(
      Uri.parse('$API_URL/recetario/pacientes/$id'),
      headers: _headers(token),
      body: jsonEncode({
        'nombre': nombre,
        'apellido': apellido,
        'tipo_documento': tipoDocumento,
        'nro_documento': nroDocumento,
        'sexo': sexo,
        'fecha_nacimiento': fechaNacimiento,
        'telefono': telefono,
        'email': email,
        'obra_social': obraSocial,
        'plan': plan,
        'nro_credencial': nroCredencial,
        'cuil': cuil,
        'observaciones': observaciones,
        'paciente_uuid': pacienteUuid,
        'pais': pais,
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo actualizar el paciente.');
    }

    return RecetarioPaciente(
      id: id,
      nombre: nombre,
      apellido: apellido,
      tipoDocumento: tipoDocumento,
      nroDocumento: nroDocumento,
      sexo: sexo,
      fechaNacimiento: fechaNacimiento,
      telefono: telefono,
      email: email,
      obraSocial: obraSocial,
      plan: plan,
      pais: pais,
      nroCredencial: nroCredencial,
      cuil: cuil,
      observaciones: observaciones,
      pacienteUuid: pacienteUuid,
    );
  }

  Future<List<RecetarioRecetaResumen>> listarRecetas() async {
    final token = await _getMedicoToken();
    final response = await http.get(
      Uri.parse('$API_URL/recetario/recetas'),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo cargar el historial.');
    }

    return ((body['recetas'] as List<dynamic>? ?? const []))
        .whereType<Map>()
        .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)))
        .map(RecetarioRecetaResumen.fromJson)
        .toList();
  }

  Future<void> anularReceta({
    required int recetaId,
    required String motivo,
  }) async {
    final token = await _getMedicoToken();
    final response = await http.patch(
      Uri.parse('$API_URL/recetario/recetas/$recetaId/anular'),
      headers: _headers(token),
      body: jsonEncode({'motivo': motivo.trim()}),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo anular la receta.');
    }
  }

  Future<List<RecetarioCertificadoResumen>> listarCertificados() async {
    final token = await _getMedicoToken();
    final response = await http.get(
      Uri.parse('$API_URL/recetario/certificados'),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo cargar el historial.');
    }

    return ((body['certificados'] as List<dynamic>? ?? const []))
        .whereType<Map>()
        .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)))
        .map(RecetarioCertificadoResumen.fromJson)
        .toList();
  }

  Future<String> certificadoHtmlUrl(int certificadoId) async {
    final token = await _getMedicoToken();
    return _buildHtmlUrlWithToken(
        '$API_URL/recetario/certificados/$certificadoId/html', token);
  }

  Future<String> ordenHtmlUrl(int ordenId) async {
    final token = await _getMedicoToken();
    return _buildHtmlUrlWithToken(
        '$API_URL/recetario/ordenes/$ordenId/html', token);
  }

  Future<List<RecetarioOrdenResumen>> listarOrdenes() async {
    final token = await _getMedicoToken();
    final response = await http.get(
      Uri.parse('$API_URL/recetario/ordenes'),
      headers: _headers(token),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      throw Exception(body['detail'] ?? 'No se pudo cargar las ordenes.');
    }

    return ((body['ordenes'] as List<dynamic>? ?? const []))
        .whereType<Map>()
        .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)))
        .map(RecetarioOrdenResumen.fromJson)
        .toList();
  }

  List<String> _splitNombreCompleto(String fullName) {
    final cleaned = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.trim().isNotEmpty)
        .toList();
    if (cleaned.isEmpty) {
      return ['Paciente', 'DocYa'];
    }
    if (cleaned.length == 1) {
      return [cleaned.first, 'DocYa'];
    }
    return [cleaned.first, cleaned.sublist(1).join(' ')];
  }

  String _mapTipoDocumento(
      dynamic tipoDocumento, dynamic numeroDocumento, dynamic dni) {
    final raw = (tipoDocumento ?? '').toString().trim().toLowerCase();
    final numero = (numeroDocumento ?? dni ?? '').toString().trim();
    if (raw == 'dni' || (raw.isEmpty && numero.isNotEmpty)) return 'DNI';
    if (raw == 'pasaporte') return 'Pasaporte';
    if (raw == 'ci' || raw.contains('cedula')) return 'CI';
    if (raw == 'lc') return 'LC';
    if (raw == 'le') return 'LE';
    if (numero.isNotEmpty) return 'DNI';
    throw Exception(
        'El paciente no tiene documento cargado para emitir una receta o certificado.');
  }

  String _mapSexo(dynamic sexo) {
    final raw = (sexo ?? '').toString().trim().toLowerCase();
    if (raw.startsWith('m')) return 'M';
    if (raw.startsWith('f')) return 'F';
    if (raw.startsWith('o') || raw.startsWith('x')) return 'X';
    throw Exception(
        'El paciente no tiene sexo cargado para emitir una receta o certificado.');
  }

  Future<RecetarioPacientePerfil> getPacienteDesdeConsulta(
      String pacienteUuid) async {
    final response = await http.get(Uri.parse('$API_URL/users/$pacienteUuid'));
    if (response.statusCode != 200) {
      final body = jsonDecode(response.body);
      throw Exception(
          body['detail'] ?? 'No se pudieron cargar los datos del paciente.');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final partes = _splitNombreCompleto(
        (data['full_name'] ?? 'Paciente DocYa').toString());
    final nroDocumento =
        (data['numero_documento'] ?? data['dni'] ?? '').toString().trim();
    if (nroDocumento.isEmpty) {
      throw Exception('El paciente no tiene documento cargado en DocYa.');
    }

    return RecetarioPacientePerfil(
      pacienteUuid: pacienteUuid,
      nombre: partes[0],
      apellido: partes[1],
      tipoDocumento: _mapTipoDocumento(
        data['tipo_documento'],
        data['numero_documento'],
        data['dni'],
      ),
      nroDocumento: nroDocumento,
      sexo: _mapSexo(data['sexo']),
      fechaNacimiento:
          (data['fecha_nacimiento'] ?? '').toString().trim().isEmpty
              ? null
              : data['fecha_nacimiento'].toString().trim(),
      telefono: (data['telefono'] ?? '').toString().trim().isEmpty
          ? null
          : data['telefono'].toString().trim(),
      email: (data['email'] ?? '').toString().trim().isEmpty
          ? null
          : data['email'].toString().trim(),
      obraSocial: (data['obra_social'] ?? '').toString().trim().isEmpty
          ? null
          : data['obra_social'].toString().trim(),
      plan: (data['plan'] ?? '').toString().trim().isEmpty
          ? null
          : data['plan'].toString().trim(),
      nroCredencial: (data['nro_credencial'] ?? '').toString().trim().isEmpty
          ? null
          : data['nro_credencial'].toString().trim(),
      pais: (data['pais'] ?? '').toString().trim().isEmpty
          ? null
          : data['pais'].toString().trim(),
    );
  }

  Future<int> ensurePacienteDesdeConsulta(String pacienteUuid) async {
    final token = await _getMedicoToken();
    final perfil = await getPacienteDesdeConsulta(pacienteUuid);
    final query = Uri.encodeQueryComponent(
      perfil.nroDocumento.isNotEmpty
          ? perfil.nroDocumento
          : '${perfil.nombre} ${perfil.apellido}',
    );

    final listResponse = await http.get(
      Uri.parse('$API_URL/recetario/pacientes?q=$query'),
      headers: _headers(token),
    );
    if (listResponse.statusCode != 200) {
      final body = jsonDecode(listResponse.body);
      throw Exception(body['detail'] ??
          'No se pudo consultar el listado de pacientes del recetario.');
    }

    final pacientes = ((jsonDecode(listResponse.body)
                as Map<String, dynamic>)['pacientes'] as List<dynamic>? ??
            [])
        .whereType<Map>()
        .map(
            (item) => item.map((key, value) => MapEntry(key.toString(), value)))
        .toList();

    Map<String, dynamic>? existente;
    for (final paciente in pacientes) {
      final mismoDocumento = (paciente['tipo_documento'] ?? '').toString() ==
              perfil.tipoDocumento &&
          (paciente['nro_documento'] ?? '').toString().trim() ==
              perfil.nroDocumento;
      final mismoEmail = perfil.email != null &&
          perfil.email!.isNotEmpty &&
          (paciente['email'] ?? '').toString().trim().toLowerCase() ==
              perfil.email!.toLowerCase();
      final mismoUuid =
          (paciente['paciente_uuid'] ?? '').toString() == pacienteUuid;
      if (mismoDocumento || mismoEmail || mismoUuid) {
        existente = paciente.cast<String, dynamic>();
        break;
      }
    }

    if (existente != null) {
      final updateResponse = await http.put(
        Uri.parse('$API_URL/recetario/pacientes/${existente['id']}'),
        headers: _headers(token),
        body: jsonEncode(perfil.toPayload()),
      );
      if (updateResponse.statusCode != 200) {
        final body = jsonDecode(updateResponse.body);
        throw Exception(body['detail'] ??
            'No se pudo sincronizar el paciente con el recetario.');
      }
      return int.parse(existente['id'].toString());
    }

    final createResponse = await http.post(
      Uri.parse('$API_URL/recetario/pacientes'),
      headers: _headers(token),
      body: jsonEncode(perfil.toPayload()),
    );
    final createBody = jsonDecode(createResponse.body);
    if (createResponse.statusCode != 201) {
      throw Exception(createBody['detail'] ??
          'No se pudo crear el paciente en el recetario.');
    }
    return int.parse(createBody['paciente_id'].toString());
  }

  String _buildHtmlUrlWithToken(String rawUrl, String token) {
    final absolute = rawUrl.startsWith('http') ? rawUrl : '$API_URL$rawUrl';
    final separator = absolute.contains('?') ? '&' : '?';
    return '$absolute${separator}token=${Uri.encodeQueryComponent(token)}';
  }

  Future<RecetarioDocumentoEmitido> emitirCertificadoDesdeConsulta({
    required String pacienteUuid,
    required int consultaId,
    required String tipoCertificado,
    required String diagnostico,
    required int? reposoDias,
    required String observaciones,
    Map<String, dynamic>? campos,
  }) async {
    final token = await _getMedicoToken();
    final pacienteId = await ensurePacienteDesdeConsulta(pacienteUuid);

    final response = await http.post(
      Uri.parse('$API_URL/recetario/certificados'),
      headers: _headers(token),
      body: jsonEncode({
        'paciente_id': pacienteId,
        'consulta_id': consultaId,
        'tipo_certificado': tipoCertificado,
        'diagnostico': diagnostico,
        'reposo_dias': reposoDias,
        'observaciones': observaciones.isEmpty ? null : observaciones,
        'campos': campos ?? const {},
      }),
    );
    final body = jsonDecode(response.body);
    if (response.statusCode != 201) {
      throw Exception(body['detail'] ?? 'No se pudo emitir el certificado.');
    }

    return RecetarioDocumentoEmitido(
      id: int.parse(body['id'].toString()),
      htmlUrl: _buildHtmlUrlWithToken(body['url_html'].toString(), token),
    );
  }

  Future<RecetarioDocumentoEmitido> emitirCertificado({
    required int pacienteId,
    required String tipoCertificado,
    required String diagnostico,
    required int? reposoDias,
    required String observaciones,
    Map<String, dynamic>? campos,
  }) async {
    final token = await _getMedicoToken();
    final response = await http.post(
      Uri.parse('$API_URL/recetario/certificados'),
      headers: _headers(token),
      body: jsonEncode({
        'paciente_id': pacienteId,
        'tipo_certificado': tipoCertificado,
        'diagnostico': diagnostico.isEmpty ? null : diagnostico,
        'reposo_dias': reposoDias,
        'observaciones': observaciones.isEmpty ? null : observaciones,
        'campos': campos ?? const {},
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(body['detail'] ?? 'No se pudo emitir el certificado.');
    }

    return RecetarioDocumentoEmitido(
      id: int.tryParse(body['id'].toString()) ?? 0,
      htmlUrl: _buildHtmlUrlWithToken(body['url_html'].toString(), token),
    );
  }

  Future<RecetarioDocumentoEmitido> emitirOrden({
    required int pacienteId,
    int? consultaId,
    required String tipoOrden,
    required List<RecetarioEstudioOrden> estudios,
    required String diagnostico,
    String? cie10,
    String? indicaciones,
    required String prioridad,
    String? obraSocial,
    String? plan,
    String? nroCredencial,
  }) async {
    final token = await _getMedicoToken();
    final response = await http.post(
      Uri.parse('$API_URL/recetario/ordenes'),
      headers: _headers(token),
      body: jsonEncode({
        'paciente_id': pacienteId,
        'consulta_id': consultaId,
        'tipo_orden': tipoOrden,
        'estudios': estudios.map((item) => item.toJson()).toList(),
        'diagnostico': diagnostico,
        'cie10': cie10 == null || cie10.trim().isEmpty ? null : cie10.trim(),
        'indicaciones': indicaciones == null || indicaciones.trim().isEmpty
            ? null
            : indicaciones.trim(),
        'prioridad': prioridad,
        'obra_social': obraSocial == null || obraSocial.trim().isEmpty
            ? null
            : obraSocial.trim(),
        'plan': plan == null || plan.trim().isEmpty ? null : plan.trim(),
        'nro_credencial': nroCredencial == null || nroCredencial.trim().isEmpty
            ? null
            : nroCredencial.trim(),
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(body['detail'] ?? 'No se pudo emitir la orden.');
    }

    return RecetarioDocumentoEmitido(
      id: int.tryParse((body['id'] ?? body['orden_id']).toString()) ?? 0,
      htmlUrl: _buildHtmlUrlWithToken(body['url_html'].toString(), token),
    );
  }

  Future<RecetarioDocumentoEmitido> emitirRecetaDesdeConsulta({
    required String pacienteUuid,
    required int consultaId,
    required String diagnostico,
    required String obraSocial,
    required String plan,
    required String nroCredencial,
    required List<Map<String, String>> medicamentos,
  }) async {
    final token = await _getMedicoToken();
    final pacienteId = await ensurePacienteDesdeConsulta(pacienteUuid);

    final response = await http.post(
      Uri.parse('$API_URL/recetario/recetas'),
      headers: _headers(token),
      body: jsonEncode({
        'paciente_id': pacienteId,
        'consulta_id': consultaId,
        'obra_social': obraSocial.isEmpty ? null : obraSocial,
        'plan': plan.isEmpty ? null : plan,
        'nro_credencial': nroCredencial.isEmpty ? null : nroCredencial,
        'id_financiador': _rctaFinanciadorId(obraSocial),
        'diagnostico': diagnostico,
        'medicamentos': medicamentos.map((med) {
          return {
            'nombre': med['nombre'],
            'ifa': med['principio_activo'],
            'nombre_comercial': med['nombre_comercial'] ?? med['nombre'],
            'regNo': med['regNo'] ?? med['codigo_alfabeta'],
            'nombreProducto': med['nombreProducto'] ?? med['nombre_comercial'],
            'nombreDroga': med['nombreDroga'] ?? med['principio_activo'],
            'forma_farmaceutica': med['forma_farmaceutica'] ?? med['categoria'],
            'concentracion': med['concentracion'],
            'presentacion': med['presentacion'],
            'cantidad': 1,
            'indicaciones': [
              med['dosis'] ?? '',
              med['frecuencia'] ?? '',
              med['duracion'] ?? '',
            ]
                .where((item) => item.trim().isNotEmpty)
                .join(', ')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim(),
            'posologia': [
              med['dosis'] ?? '',
              med['frecuencia'] ?? '',
              med['duracion'] ?? '',
            ]
                .where((item) => item.trim().isNotEmpty)
                .join(', ')
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim(),
            'permiteSustitucion': 'N',
            'tratamiento': 0,
            'forzarDuplicado': med['requiereDuplicado'] == 'true',
          };
        }).toList(),
      }),
    );
    final body = jsonDecode(response.body);
    if (response.statusCode != 201) {
      throw Exception(body['detail'] ?? 'No se pudo emitir la receta.');
    }

    return RecetarioDocumentoEmitido(
      id: int.parse(body['receta_id'].toString()),
      htmlUrl: _buildHtmlUrlWithToken(body['url_html'].toString(), token),
    );
  }

  Future<RecetarioDocumentoEmitido> emitirReceta({
    required int pacienteId,
    required String diagnostico,
    required String obraSocial,
    required String plan,
    required String nroCredencial,
    required List<Map<String, String>> medicamentos,
  }) async {
    final token = await _getMedicoToken();
    final response = await http.post(
      Uri.parse('$API_URL/recetario/recetas'),
      headers: _headers(token),
      body: jsonEncode({
        'paciente_id': pacienteId,
        'obra_social': obraSocial.isEmpty ? null : obraSocial,
        'plan': plan.isEmpty ? null : plan,
        'nro_credencial': nroCredencial.isEmpty ? null : nroCredencial,
        'id_financiador': _rctaFinanciadorId(obraSocial),
        'diagnostico': diagnostico.isEmpty ? null : diagnostico,
        'medicamentos': medicamentos.map((med) {
          return {
            'nombre': med['nombre'],
            'ifa': med['principio_activo'],
            'nombre_comercial': med['nombre_comercial'] ?? med['nombre'],
            'regNo': med['regNo'] ?? med['codigo_alfabeta'],
            'nombreProducto': med['nombreProducto'] ?? med['nombre_comercial'],
            'nombreDroga': med['nombreDroga'] ?? med['principio_activo'],
            'forma_farmaceutica': med['forma_farmaceutica'] ?? med['categoria'],
            'concentracion': med['concentracion'],
            'presentacion': med['presentacion'],
            'cantidad': int.tryParse((med['cantidad'] ?? '1').toString()) ?? 1,
            'indicaciones': (med['indicaciones'] ?? '').trim(),
            'posologia': (med['indicaciones'] ?? '').trim(),
            'permiteSustitucion': 'N',
            'tratamiento': 0,
            'forzarDuplicado': med['requiereDuplicado'] == 'true',
          };
        }).toList(),
      }),
    );
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 201) {
      throw Exception(body['detail'] ?? 'No se pudo emitir la receta.');
    }

    return RecetarioDocumentoEmitido(
      id: int.tryParse(body['receta_id'].toString()) ?? 0,
      htmlUrl: _buildHtmlUrlWithToken(body['url_html'].toString(), token),
    );
  }
}
