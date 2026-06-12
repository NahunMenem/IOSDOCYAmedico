import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/MedicoEnCasaScreen.dart';
import '../screens/consulta_en_camino_screen.dart';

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
  final direccion = (data["direccion"] ?? "").toString();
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
          tiempoEstimadoMin: tiempoEstimadoMin,
        )
      : MedicoEnCasaScreen(
          tipo: tipo,
          consultaId: consultaId,
          medicoId: medicoId,
          pacienteUuid: pacienteUuid,
          pacienteNombre: pacienteNombre,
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
          },
        );

  return MaterialPageRoute(builder: (_) => widget);
}
