import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/MedicoEnCasaScreen.dart';
import '../screens/consulta_en_camino_screen.dart';
import '../screens/teleconsulta_room_screen.dart';
import 'active_consultation_service.dart';

String _normalizarTipoProfesional(Map<String, dynamic> data) {
  final raw = (data["profesional_tipo"] ??
          data["tipo_profesional"] ??
          data["medico_tipo"] ??
          data["tipo"] ??
          "medico")
      .toString()
      .toLowerCase()
      .trim();

  if (raw.contains("enfer")) return "enfermero";
  if (raw.contains("med") || raw.contains("doctor") || raw == "dr") {
    return "medico";
  }

  return "medico";
}

Route<dynamic> buildConsultaRoute({
  required Map<String, dynamic> data,
  required String profesionalId,
}) {
  final estado = (data["estado"] ?? "").toString();
  final tipo = _normalizarTipoProfesional(data);
  final consultaId = int.parse(data["id"].toString());
  final medicoId = int.parse(profesionalId);
  final pacienteUuid = (data["paciente_uuid"] ?? "").toString();
  final pacienteNombre = (data["paciente_nombre"] ?? "Paciente").toString();
  final pacienteFotoPerfil = (data["paciente_foto_perfil"] ?? "").toString();
  final solicitanteNombre = (data["solicitante_nombre"] ?? "").toString();
  final pacienteEdad = int.tryParse(data["paciente_edad"]?.toString() ?? '');
  final direccion = (data["direccion"] ?? "").toString();
  final indicacionesDomicilio =
      (data["indicaciones_domicilio"] ?? "").toString();
  final telefono = (data["paciente_telefono"] ?? "").toString();
  final motivo = (data["motivo"] ?? "").toString();
  final categoriaConsulta = (data["categoria_consulta"] ?? "").toString();
  final pacienteMenorNombre = (data["paciente_menor_nombre"] ?? "").toString();
  final pacienteMenorDni = (data["paciente_menor_dni"] ?? "").toString();
  final pacienteMenorFechaNacimiento =
      (data["paciente_menor_fecha_nacimiento"] ?? "").toString();
  final pacienteMenorSexo = (data["paciente_menor_sexo"] ?? "").toString();
  final responsableVinculo = (data["responsable_vinculo"] ?? "").toString();
  final lat = (data["lat"] as num?)?.toDouble() ?? 0;
  final lng = (data["lng"] as num?)?.toDouble() ?? 0;
  final tiempoEstimadoMin = (data["tiempo_estimado_min"] as num?)?.toInt();

  final widget = (estado == "aceptada" || estado == "en_camino")
      ? ConsultaEnCaminoScreen(
          tipo: tipo,
          estado: estado,
          consultaId: consultaId,
          medicoId: medicoId,
          pacienteUuid: pacienteUuid,
          pacienteNombre: pacienteNombre,
          pacienteFotoPerfil: pacienteFotoPerfil,
          solicitanteNombre: solicitanteNombre,
          pacienteEdad: pacienteEdad,
          direccion: direccion,
          indicacionesDomicilio: indicacionesDomicilio,
          telefono: telefono,
          motivo: motivo,
          categoriaConsulta: categoriaConsulta,
          pacienteMenorNombre: pacienteMenorNombre,
          pacienteMenorDni: pacienteMenorDni,
          pacienteMenorFechaNacimiento: pacienteMenorFechaNacimiento,
          pacienteMenorSexo: pacienteMenorSexo,
          responsableVinculo: responsableVinculo,
          lat: lat,
          lng: lng,
          tiempoEstimadoMin: tiempoEstimadoMin,
        )
      : MedicoEnCasaScreen(
          tipo: tipo,
          consultaId: consultaId,
          medicoId: medicoId,
          pacienteUuid: pacienteUuid,
          pacienteNombre: pacienteNombre,
          pacienteFotoPerfil: pacienteFotoPerfil,
          solicitanteNombre: solicitanteNombre,
          direccion: direccion,
          telefono: telefono,
          motivo: motivo,
          categoriaConsulta: categoriaConsulta,
          pacienteMenorNombre: pacienteMenorNombre,
          pacienteMenorDni: pacienteMenorDni,
          pacienteMenorFechaNacimiento: pacienteMenorFechaNacimiento,
          pacienteMenorSexo: pacienteMenorSexo,
          responsableVinculo: responsableVinculo,
          lat: lat,
          lng: lng,
          consultaIniciadaInicial:
              estado == "en_domicilio" || estado == "en_curso",
          onFinalizar: () async {
            final prefs = await SharedPreferences.getInstance();
            await prefs.remove("consulta_activa_id");
            ActiveConsultationService.instance.limpiar();
          },
        );

  return MaterialPageRoute(builder: (_) => widget);
}

/// Punto único de reconexión para el profesional, alimentado por
/// [ActiveConsultationService]. Decide si la consulta activa es
/// teleconsulta (entra directo a la sala, sin volver a aceptar nada) o
/// domicilio (reutiliza [buildConsultaRoute], la misma lógica que ya usa
/// el manejo de push notifications, para no duplicarla).
Route<dynamic> buildActiveConsultationRoute(
  ActiveConsultationInfo info, {
  required String medicoId,
}) {
  if (info.esTeleconsulta) {
    return MaterialPageRoute(
      builder: (_) => TeleconsultaRoomScreen(
        consultaId: info.consultaId,
        medicoId: int.tryParse(medicoId) ?? 0,
        roomUrl: info.videoUrl ?? '',
        pacienteUuid: info.pacienteUuid,
        pacienteNombre: info.pacienteNombre,
        pacienteTelefono: info.pacienteTelefono,
        pacienteMenorNombre: info.pacienteMenorNombre,
        pacienteMenorDni: info.pacienteMenorDni,
        pacienteMenorFechaNacimiento: info.pacienteMenorFechaNacimiento,
        pacienteMenorSexo: info.pacienteMenorSexo,
        responsableVinculo: info.responsableVinculo,
        categoriaConsulta: info.categoriaConsulta,
      ),
    );
  }

  return buildConsultaRoute(
    data: {
      'id': info.consultaId,
      'estado': info.estado,
      'profesional_tipo': info.tipo,
      'paciente_uuid': info.pacienteUuid,
      'paciente_nombre': info.pacienteNombre,
      'paciente_foto_perfil': info.pacienteFotoPerfil ?? '',
      'solicitante_nombre': info.solicitanteNombre,
      'paciente_edad': info.pacienteEdad,
      'paciente_telefono': info.pacienteTelefono,
      'direccion': info.direccion,
      'motivo': info.motivo,
      'categoria_consulta': info.categoriaConsulta,
      'paciente_menor_nombre': info.pacienteMenorNombre,
      'paciente_menor_dni': info.pacienteMenorDni,
      'paciente_menor_fecha_nacimiento': info.pacienteMenorFechaNacimiento,
      'paciente_menor_sexo': info.pacienteMenorSexo,
      'responsable_vinculo': info.responsableVinculo,
      'lat': info.lat,
      'lng': info.lng,
    },
    profesionalId: medicoId,
  );
}
