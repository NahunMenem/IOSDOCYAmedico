import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/recetario_service.dart';
import 'recetario_orden_screen.dart';

class OrdenDesdeConsultaScreen extends StatefulWidget {
  final String pacienteUuid;
  final int consultaId;

  const OrdenDesdeConsultaScreen({
    super.key,
    required this.pacienteUuid,
    required this.consultaId,
  });

  @override
  State<OrdenDesdeConsultaScreen> createState() =>
      _OrdenDesdeConsultaScreenState();
}

class _OrdenDesdeConsultaScreenState extends State<OrdenDesdeConsultaScreen> {
  late final Future<RecetarioPaciente> _pacienteFuture;

  @override
  void initState() {
    super.initState();
    _pacienteFuture = _cargarPaciente();
  }

  Future<RecetarioPaciente> _cargarPaciente() async {
    final service = RecetarioService.instance;
    final perfil = await service.getPacienteDesdeConsulta(widget.pacienteUuid);
    final pacienteId =
        await service.ensurePacienteDesdeConsulta(widget.pacienteUuid);
    return RecetarioPaciente(
      id: pacienteId,
      nombre: perfil.nombre,
      apellido: perfil.apellido,
      tipoDocumento: perfil.tipoDocumento,
      nroDocumento: perfil.nroDocumento,
      sexo: perfil.sexo,
      fechaNacimiento: perfil.fechaNacimiento,
      telefono: perfil.telefono,
      email: perfil.email,
      obraSocial: perfil.obraSocial,
      plan: perfil.plan,
      nroCredencial: perfil.nroCredencial,
      pacienteUuid: perfil.pacienteUuid,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RecetarioPaciente>(
      future: _pacienteFuture,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return RecetarioOrdenScreen(
            paciente: snapshot.data!,
            consultaId: widget.consultaId,
          );
        }
        return Scaffold(
          backgroundColor: const Color(0xFF06161D),
          appBar: AppBar(
            title: Text(
              'Orden médica',
              style: GoogleFonts.manrope(fontWeight: FontWeight.w800),
            ),
            centerTitle: true,
            backgroundColor: Colors.transparent,
            foregroundColor: const Color(0xFFE5F6F8),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: snapshot.hasError
                  ? Text(
                      'No se pudo preparar el paciente:\n${snapshot.error}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70),
                    )
                  : const CircularProgressIndicator(
                      color: Color(0xFF25D7C8),
                    ),
            ),
          ),
        );
      },
    );
  }
}
