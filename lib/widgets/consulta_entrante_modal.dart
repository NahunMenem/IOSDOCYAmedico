import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibration/vibration.dart';

import 'package:docya_pro/main.dart' show navigatorKey;

import '../globals.dart';
import '../services/consulta_navigation.dart';
import '../services/consultation_offer_state.dart';
import '../services/active_consultation_service.dart';
import '../widgets/docya_snackbar.dart';

bool _modalConsultaAbierto = false;
DateTime? _modalConsultaAbiertoDesde;
const int _modalConsultaTimeoutSeconds = 20;
const int _modalConsultaGuardSeconds = 30;

// El modal entrante es una alerta breve. La consulta sigue visible en
// Consultas hasta que venza la ventana general definida por el backend.
int _segundosRestantesModal(dynamic expiraEn) {
  return _modalConsultaTimeoutSeconds;
}

String _normalizarTipoProfesional(Map<String, dynamic> datos) {
  final raw = (datos['profesional_tipo'] ??
          datos['tipo_profesional'] ??
          datos['medico_tipo'] ??
          datos['tipo'] ??
          'medico')
      .toString()
      .toLowerCase()
      .trim();

  if (raw.contains('enfer')) return 'enfermero';
  if (raw.contains('med') || raw.contains('doctor') || raw == 'dr') {
    return 'medico';
  }

  return 'medico';
}

int? _montoEntero(dynamic value) {
  if (value is num) return value.round();
  return int.tryParse(value?.toString() ?? '');
}

String _pesos(int monto) => monto.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]}.',
    );

void _resetModalConsultaGuard() {
  _modalConsultaAbierto = false;
  _modalConsultaAbiertoDesde = null;
}

Future<void> _abrirConsultaAceptada({
  required String profesionalId,
  required Map<String, dynamic> datos,
  required String pacienteNombre,
  required String tipo,
}) async {
  debugPrint(
    '_abrirConsultaAceptada consulta=${datos["id"]} estado=${datos["estado"]} profesional=$profesionalId tipo=$tipo',
  );
  final navigator = navigatorKey.currentState;
  if (navigator == null) {
    debugPrint('No se pudo navegar: navigatorKey.currentState es null');
    return;
  }

  debugPrint('Push a pantalla de consulta');
  await navigator.push(
    buildConsultaRoute(
      data: {
        ...datos,
        "paciente_nombre": pacienteNombre,
        "tipo": tipo,
      },
      profesionalId: profesionalId,
    ),
  );
}

Future<void> _abrirConsultaAceptadaRefrescandoEstado({
  required String profesionalId,
  required Map<String, dynamic> datos,
  required String pacienteNombre,
  required String tipo,
}) async {
  Map<String, dynamic> dataParaNavegar = {
    ...datos,
    "estado": "aceptada",
    "paciente_nombre": pacienteNombre,
    "tipo": tipo,
  };

  try {
    final consultaId = datos["id"];
    final res = await http.get(
      Uri.parse('$API_URL/consultas/$consultaId'),
      headers: {'Content-Type': 'application/json'},
    );

    if (res.statusCode == 200) {
      final fresca = jsonDecode(res.body) as Map<String, dynamic>;
      dataParaNavegar = {
        ...fresca,
        "paciente_nombre": fresca["paciente_nombre"] ?? pacienteNombre,
        "tipo": fresca["tipo"] ?? tipo,
      };
      debugPrint(
        'Estado refrescado antes de navegar: consulta=$consultaId estado=${dataParaNavegar["estado"]}',
      );
    } else {
      debugPrint(
        'No se pudo refrescar consulta antes de navegar. status=${res.statusCode}',
      );
    }
  } catch (e) {
    debugPrint('Error refrescando consulta antes de navegar: $e');
  }

  await _abrirConsultaAceptada(
    profesionalId: profesionalId,
    datos: dataParaNavegar,
    pacienteNombre: pacienteNombre,
    tipo: tipo,
  );
}

Future<bool?> mostrarConsultaEntrante(
  BuildContext context,
  String profesionalId, [
  Map<String, dynamic>? consultaPrevia,
]) async {
  debugPrint(
      'mostrarConsultaEntrante() inicio para profesional $profesionalId');

  if (_modalConsultaAbierto) {
    final abiertoDesde = _modalConsultaAbiertoDesde;
    final vencido = abiertoDesde == null ||
        DateTime.now().difference(abiertoDesde) >
            const Duration(seconds: _modalConsultaGuardSeconds);

    if (vencido) {
      debugPrint('Guard del modal vencido; se resetea y se reintenta abrir');
      _resetModalConsultaGuard();
    } else {
      debugPrint('Modal ya abierto, se ignora nueva consulta');
      return null;
    }
  }

  _modalConsultaAbierto = true;
  _modalConsultaAbiertoDesde = DateTime.now();

  Timer? timer;
  Timer? vibrationTimer;
  AudioPlayer? ringtonePlayer;
  var segundosRestantes = _modalConsultaTimeoutSeconds;
  var consultaExpirada = false;
  var accionEnCurso = false;
  var modalMostrado = false;

  Future<void> startAlertLoop() async {
    try {
      ringtonePlayer = AudioPlayer()
        ..setReleaseMode(ReleaseMode.loop)
        ..setPlayerMode(PlayerMode.mediaPlayer);
      await ringtonePlayer!.play(AssetSource('sounds/alert.mp3'));
    } catch (e) {
      debugPrint('No se pudo iniciar el ringtone del modal: $e');
    }

    try {
      if (await Vibration.hasVibrator() == true) {
        vibrationTimer = Timer.periodic(const Duration(seconds: 4), (_) {
          Vibration.vibrate(pattern: [0, 250, 120, 250]);
        });
      }
    } catch (e) {
      debugPrint('No se pudo iniciar la vibracion del modal: $e');
    }
  }

  Future<void> stopAlertLoop() async {
    vibrationTimer?.cancel();
    vibrationTimer = null;

    final player = ringtonePlayer;
    ringtonePlayer = null;
    if (player == null) return;

    try {
      await player.stop();
    } catch (_) {}
    try {
      await player.dispose();
    } catch (_) {}
  }

  try {
    http.Response? response;
    Map<String, dynamic>? datos;

    if (consultaPrevia != null && consultaPrevia['consulta_id'] != null) {
      final consultaId = consultaPrevia['consulta_id'];
      final payloadCompleto = (consultaPrevia['paciente_nombre'] != null &&
              consultaPrevia['direccion'] != null &&
              consultaPrevia['motivo'] != null)
          ? Map<String, dynamic>.from(consultaPrevia)
          : null;

      if (payloadCompleto != null) {
        payloadCompleto['id'] ??= consultaId;
        payloadCompleto['estado'] ??= 'pendiente';
        datos = payloadCompleto;
        debugPrint('Modal usara payload directo para consulta id=$consultaId');
      } else {
        try {
          response = await http.get(
            Uri.parse('$API_URL/consultas/$consultaId'),
            headers: {'Content-Type': 'application/json'},
          );
          if (response.statusCode == 200) {
            debugPrint('Modal recupero consulta por id=$consultaId');
          } else {
            debugPrint(
              'Modal no pudo recuperar consulta id=$consultaId. status=${response.statusCode}',
            );
            response = null;
          }
        } catch (e) {
          debugPrint('Error recuperando consulta por id=$consultaId: $e');
        }
      }
    }

    if (datos == null) {
      response ??= await http.get(
        Uri.parse('$API_URL/consultas/asignadas/$profesionalId'),
        headers: {'Content-Type': 'application/json'},
      );
    }

    if (datos == null && response!.statusCode != 200) {
      debugPrint(
        '/consultas/asignadas/$profesionalId devolvio ${response.statusCode}',
      );
      _resetModalConsultaGuard();
      return null;
    }

    if (datos == null) {
      final consulta = jsonDecode(response!.body);
      datos = consulta['consulta'] ?? consulta;
    }

    if (datos == null || datos['id'] == null) {
      debugPrint(
        'Sin consulta asignada en payload: ${response?.body ?? jsonEncode(consultaPrevia)}',
      );
      _resetModalConsultaGuard();
      return null;
    }

    final datosMap = datos;

    debugPrint(
      'Consulta recibida para modal: id=${datosMap["id"]}, estado=${datosMap["estado"]}',
    );

    segundosRestantes = _segundosRestantesModal(datosMap['expira_en']);
    debugPrint(
      'Modal consulta ${datosMap["id"]}: segundos restantes calculados=$segundosRestantes',
    );

    final pacienteNombre =
        (datosMap['paciente_nombre'] ?? 'Paciente').toString();
    final partesNombre = pacienteNombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((parte) => parte.isNotEmpty)
        .toList();
    final iniciales = (partesNombre.isEmpty ? ['P'] : partesNombre)
        .map((parte) => parte.substring(0, 1))
        .take(2)
        .join()
        .toUpperCase();
    final distanciaInfo =
        '${datosMap["distancia_km"] ?? "?"} km • ${datosMap["tiempo_estimado_min"] ?? "?"} min';
    final tipo = _normalizarTipoProfesional(datosMap);
    var metodoPago = (datosMap['metodo_pago'] ?? '').toString().toLowerCase();
    var montoPaciente = _montoEntero(
      datosMap['monto_a_cobrar'] ?? datosMap['precio_final'],
    );
    var honorarioProfesional = _montoEntero(
      datosMap['monto_profesional'] ?? datosMap['neto_profesional'],
    );

    // El estado de pago expone el importe ya fijado en la consulta. Así el
    // médico ve su honorario y, si es efectivo, el total que debe cobrar.
    try {
      final pagoRes = await http
          .get(Uri.parse('$API_URL/consultas/${datosMap["id"]}/estado_pago'))
          .timeout(const Duration(seconds: 3));
      if (pagoRes.statusCode == 200) {
        final pago = jsonDecode(pagoRes.body) as Map<String, dynamic>;
        metodoPago = (pago['metodo'] ?? metodoPago).toString().toLowerCase();
        montoPaciente ??= _montoEntero(pago['monto_a_cobrar']);
        honorarioProfesional ??= _montoEntero(pago['monto_profesional']);
      }
    } catch (_) {
      // El modal sigue siendo utilizable aunque no se pueda obtener el detalle.
    }

    if (datosMap['estado'] == 'aceptada' ||
        datosMap['estado'] == 'en_camino' ||
        datosMap['estado'] == 'en_domicilio' ||
        datosMap['estado'] == 'en_curso') {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('consulta_activa_id', datosMap['id'].toString());
      debugPrint(
        'consulta_activa_id guardado desde modal: ${datosMap["id"]} estado=${datosMap["estado"]}',
      );
      _resetModalConsultaGuard();

      await _abrirConsultaAceptada(
        profesionalId: profesionalId,
        datos: datosMap,
        pacienteNombre: pacienteNombre,
        tipo: tipo,
      );
      debugPrint('Navegacion directa a MedicoEnCasaScreen');
      return true;
    }

    if ((datosMap['estado'] ?? '').toString() == 'pendiente' &&
        segundosRestantes <= 0) {
      debugPrint(
        'Consulta ${datosMap["id"]} ya llego vencida al modal; no se muestra.',
      );
      try {
        await http.post(
          Uri.parse('$API_URL/consultas/${datosMap["id"]}/timeout'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'medico_id': profesionalId}),
        );
      } catch (e) {
        debugPrint('No se pudo informar timeout inmediato: $e');
      }
      _resetModalConsultaGuard();
      return null;
    }

    await startAlertLoop();

    if (!context.mounted) {
      debugPrint('Context desmontado antes de abrir modal');
      _resetModalConsultaGuard();
      return null;
    }

    // Avisar al backend que el médico abrió el modal → extiende la ventana a 10 min
    try {
      await http
          .post(
            Uri.parse('$API_URL/consultas/${datosMap["id"]}/modal_abierto'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'medico_id': profesionalId}),
          )
          .timeout(const Duration(seconds: 5));
    } catch (_) {}

    modalMostrado = true;
    consultationOffer.value = datosMap;
    final result = await showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            timer ??= Timer.periodic(const Duration(seconds: 1), (t) async {
              final nuevosSegundos =
                  segundosRestantes > 0 ? segundosRestantes - 1 : 0;

              if (nuevosSegundos > 0) {
                if (segundosRestantes != nuevosSegundos) {
                  setModalState(() => segundosRestantes = nuevosSegundos);
                }
                return;
              }

              segundosRestantes = 0;
              t.cancel();
              consultaExpirada = true;
              setModalState(() {});
              await stopAlertLoop();

              try {
                await http.post(
                  Uri.parse('$API_URL/consultas/${datosMap["id"]}/timeout'),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode({'medico_id': profesionalId}),
                );
              } catch (_) {}

              if (Navigator.of(modalContext).canPop()) {
                Navigator.of(modalContext, rootNavigator: true).pop(null);
                Future.delayed(const Duration(milliseconds: 200), () {
                  final navCtx = navigatorKey.currentContext;
                  if (navCtx != null) {
                    DocYaSnackbar.show(
                      navCtx,
                      title: 'Tiempo agotado',
                      message: 'La consulta fue reasignada',
                      type: SnackType.warning,
                    );
                  }
                });
              }
            });

            return Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(modalContext).size.height * 0.50,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: const Color(0xFF14B8A6).withValues(alpha: 0.18),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x22000000),
                          blurRadius: 28,
                          offset: Offset(0, 14),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final compact = constraints.maxHeight < 520;
                          final ultraCompact = constraints.maxHeight < 470;
                          final horizontalPadding = ultraCompact ? 12.0 : 16.0;
                          final verticalPadding = ultraCompact ? 8.0 : 10.0;
                          final gapSmall = ultraCompact ? 6.0 : 10.0;
                          final gapMedium = ultraCompact ? 8.0 : 12.0;
                          final badgeFont = ultraCompact ? 11.0 : 12.0;
                          final labelFont = ultraCompact ? 11.0 : 12.0;
                          final nameFont = ultraCompact ? 17.0 : 19.0;
                          final avatarSize = ultraCompact ? 44.0 : 50.0;
                          final cardPadding = ultraCompact ? 12.0 : 14.0;
                          final buttonVertical = ultraCompact ? 13.0 : 16.0;
                          final buttonRadius = ultraCompact ? 16.0 : 18.0;
                          final showHandle = !ultraCompact;
                          final content = Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (showHandle)
                                Center(
                                  child: Container(
                                    width: 44,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFCBD5E1),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                  ),
                                ),
                              SizedBox(height: showHandle ? gapMedium : 0),
                              Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: ultraCompact ? 10 : 12,
                                        vertical: ultraCompact ? 6 : 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE7FAF7),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'Consulta entrante',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.manrope(
                                          color: const Color(0xFF0F766E),
                                          fontSize: badgeFont,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: ultraCompact ? 8 : 10),
                                  _timerBadge(
                                    segundosRestantes,
                                    compact: compact,
                                  ),
                                ],
                              ),
                              SizedBox(height: gapSmall),
                              Container(
                                padding: EdgeInsets.all(cardPadding),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(
                                    ultraCompact ? 18 : 20,
                                  ),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: avatarSize,
                                      height: avatarSize,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF14B8A6),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        iniciales,
                                        style: GoogleFonts.manrope(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: ultraCompact ? 14 : 16,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: ultraCompact ? 10 : 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Paciente asignado',
                                            style: GoogleFonts.manrope(
                                              color: const Color(0xFF64748B),
                                              fontSize: labelFont,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          SizedBox(
                                              height: ultraCompact ? 1 : 2),
                                          Text(
                                            pacienteNombre,
                                            maxLines: ultraCompact ? 1 : 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: GoogleFonts.manrope(
                                              color: const Color(0xFF0F172A),
                                              fontSize: nameFont,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: gapSmall),
                              Wrap(
                                spacing: ultraCompact ? 8 : 10,
                                runSpacing: ultraCompact ? 6 : 8,
                                children: [
                                  _metricPill(
                                    PhosphorIconsRegular.stethoscope,
                                    tipo == 'enfermero'
                                        ? 'Enfermeria'
                                        : 'Medico',
                                    compact: compact,
                                  ),
                                  _metricPill(
                                    PhosphorIconsRegular.car,
                                    distanciaInfo,
                                    compact: compact,
                                  ),
                                  if (datosMap['paciente_edad'] != null &&
                                      datosMap['paciente_edad']
                                          .toString()
                                          .isNotEmpty)
                                    _metricPill(
                                      PhosphorIconsRegular.cake,
                                      '${datosMap['paciente_edad']} años',
                                      compact: compact,
                                    ),
                                  if (metodoPago == 'transferencia')
                                    _metricPill(
                                      PhosphorIconsRegular.bank,
                                      'Transferencia pagada',
                                      compact: compact,
                                    ),
                                  if (metodoPago == 'tarjeta')
                                    _metricPill(
                                      PhosphorIconsRegular.creditCard,
                                      'Pago por la app',
                                      compact: compact,
                                    ),
                                  if (metodoPago == 'saldo_mp')
                                    _metricPill(
                                      PhosphorIconsRegular.wallet,
                                      'Saldo Mercado Pago',
                                      compact: compact,
                                    ),
                                  if (metodoPago == 'efectivo')
                                    _metricPill(
                                      PhosphorIconsRegular.money,
                                      'Cobrar en efectivo',
                                      compact: compact,
                                    ),
                                ],
                              ),
                              SizedBox(height: gapSmall),
                              if (honorarioProfesional != null)
                                _resumenHonorarioEntrante(
                                  honorario: honorarioProfesional,
                                  montoPaciente: montoPaciente,
                                  esEfectivo: metodoPago == 'efectivo',
                                  compact: compact,
                                ),
                              if (honorarioProfesional != null)
                                SizedBox(height: gapSmall),
                              _infoTile(
                                PhosphorIconsRegular.mapPin,
                                'Direccion',
                                datosMap['direccion'] ?? '-',
                                compact: compact,
                              ),
                              _motivoTile(
                                (datosMap['motivo'] ?? '-').toString(),
                                compact: compact,
                              ),
                              if (tipo == 'enfermero')
                                _recordatorioDescartables(
                                  datosMap['motivo'] ?? '',
                                  compact: compact,
                                ),
                              SizedBox(height: ultraCompact ? 6 : 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: (consultaExpirada ||
                                              accionEnCurso)
                                          ? null
                                          : () async {
                                              accionEnCurso = true;
                                              timer?.cancel();
                                              await stopAlertLoop();
                                              Navigator.of(
                                                modalContext,
                                                rootNavigator: true,
                                              ).pop(false);

                                              try {
                                                await http.post(
                                                  Uri.parse(
                                                    '$API_URL/consultas/${datosMap["id"]}/rechazar',
                                                  ),
                                                  headers: {
                                                    'Content-Type':
                                                        'application/json',
                                                  },
                                                  body: jsonEncode({
                                                    'medico_id': profesionalId,
                                                  }),
                                                );
                                              } catch (_) {}

                                              Future.delayed(
                                                const Duration(
                                                    milliseconds: 200),
                                                () {
                                                  final navCtx = navigatorKey
                                                      .currentContext;
                                                  if (navCtx != null) {
                                                    DocYaSnackbar.show(
                                                      navCtx,
                                                      title:
                                                          'Consulta rechazada',
                                                      message:
                                                          'Fue reasignada a otro profesional',
                                                      type: SnackType.info,
                                                    );
                                                  }
                                                },
                                              );
                                            },
                                      style: OutlinedButton.styleFrom(
                                        side: const BorderSide(
                                          color: Color(0xFFFCA5A5),
                                        ),
                                        foregroundColor:
                                            const Color(0xFFB42318),
                                        backgroundColor: Colors.white,
                                        padding: EdgeInsets.symmetric(
                                          vertical: buttonVertical,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              buttonRadius),
                                        ),
                                      ),
                                      child: Text(
                                        'Rechazar',
                                        style: GoogleFonts.manrope(
                                          color: const Color(0xFFB42318),
                                          fontWeight: FontWeight.w800,
                                          fontSize: ultraCompact ? 13 : 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: ultraCompact ? 8 : 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: (consultaExpirada ||
                                              accionEnCurso)
                                          ? null
                                          : () async {
                                              accionEnCurso = true;
                                              timer?.cancel();
                                              await stopAlertLoop();
                                              final activeService =
                                                  ActiveConsultationService
                                                      .instance;
                                              final permitido =
                                                  await activeService
                                                      .reservarAceptacion(
                                                          profesionalId);
                                              if (!permitido) {
                                                if (modalContext.mounted) {
                                                  Navigator.of(
                                                    modalContext,
                                                    rootNavigator: true,
                                                  ).pop(null);
                                                }
                                                final navCtx =
                                                    navigatorKey.currentContext;
                                                if (navCtx != null) {
                                                  DocYaSnackbar.show(
                                                    navCtx,
                                                    title:
                                                        'No se puede aceptar otra consulta',
                                                    message: activeService
                                                                .current !=
                                                            null
                                                        ? 'Finalizá la consulta actual antes de aceptar otra.'
                                                        : 'No pudimos verificar si tenés una consulta activa. Reintentá cuando tengas conexión.',
                                                    type: SnackType.warning,
                                                  );
                                                }
                                                return;
                                              }
                                              try {
                                                final resp = await http.post(
                                                  Uri.parse(
                                                    '$API_URL/consultas/${datosMap["id"]}/aceptar',
                                                  ),
                                                  headers: {
                                                    'Content-Type':
                                                        'application/json',
                                                  },
                                                  body: jsonEncode({
                                                    'medico_id': profesionalId,
                                                  }),
                                                );

                                                if (!modalContext.mounted) {
                                                  return;
                                                }
                                                if (resp.statusCode == 200) {
                                                  await activeService
                                                      .refrescar(profesionalId);
                                                  final prefs =
                                                      await SharedPreferences
                                                          .getInstance();
                                                  await prefs.setString(
                                                    'consulta_activa_id',
                                                    datosMap['id'].toString(),
                                                  );
                                                  debugPrint(
                                                    'Aceptada consulta ${datosMap["id"]}. consulta_activa_id guardado',
                                                  );

                                                  Navigator.of(
                                                    modalContext,
                                                    rootNavigator: true,
                                                  ).pop(true);

                                                  Future.delayed(
                                                    const Duration(
                                                      milliseconds: 200,
                                                    ),
                                                    () {
                                                      final navCtx =
                                                          navigatorKey
                                                              .currentContext;
                                                      if (navCtx == null) {
                                                        return;
                                                      }

                                                      DocYaSnackbar.show(
                                                        navCtx,
                                                        title:
                                                            'Consulta aceptada',
                                                        message:
                                                            'Dirigite al domicilio',
                                                        type: SnackType.success,
                                                      );

                                                      debugPrint(
                                                        'Intentando navegar post-aceptacion consulta ${datosMap["id"]}',
                                                      );
                                                      _abrirConsultaAceptadaRefrescandoEstado(
                                                        profesionalId:
                                                            profesionalId,
                                                        datos: datosMap,
                                                        pacienteNombre:
                                                            pacienteNombre,
                                                        tipo: tipo,
                                                      );
                                                    },
                                                  );
                                                } else if (resp.statusCode ==
                                                    400) {
                                                  Navigator.of(
                                                    modalContext,
                                                    rootNavigator: true,
                                                  ).pop(null);

                                                  Future.delayed(
                                                    const Duration(
                                                      milliseconds: 200,
                                                    ),
                                                    () {
                                                      final navCtx =
                                                          navigatorKey
                                                              .currentContext;
                                                      if (navCtx != null) {
                                                        DocYaSnackbar.show(
                                                          navCtx,
                                                          title:
                                                              'Tiempo agotado',
                                                          message:
                                                              'La consulta ya fue reasignada',
                                                          type:
                                                              SnackType.warning,
                                                        );
                                                      }
                                                    },
                                                  );
                                                } else {
                                                  accionEnCurso = false;
                                                  if (modalContext.mounted) {
                                                    DocYaSnackbar.show(
                                                      modalContext,
                                                      title: 'Error',
                                                      message:
                                                          'No se pudo aceptar',
                                                      type: SnackType.error,
                                                    );
                                                  }
                                                }
                                              } catch (_) {
                                                accionEnCurso = false;
                                                if (modalContext.mounted) {
                                                  DocYaSnackbar.show(
                                                    modalContext,
                                                    title: 'Error de conexión',
                                                    message:
                                                        'No se pudo confirmar la aceptación. Intentá nuevamente.',
                                                    type: SnackType.error,
                                                  );
                                                }
                                              } finally {
                                                activeService
                                                    .liberarReservaAceptacion();
                                              }
                                            },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF14B8A6),
                                        foregroundColor: Colors.white,
                                        elevation: 0,
                                        padding: EdgeInsets.symmetric(
                                          vertical: buttonVertical,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              buttonRadius),
                                        ),
                                      ),
                                      child: Text(
                                        'Aceptar',
                                        style: GoogleFonts.manrope(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: ultraCompact ? 13 : 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );

                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: SingleChildScrollView(
                                  child: Padding(
                                    padding: EdgeInsets.fromLTRB(
                                        horizontalPadding,
                                        verticalPadding,
                                        horizontalPadding,
                                        0),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: content.children
                                          .take(content.children.length - 1)
                                          .toList(),
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(horizontalPadding,
                                    8, horizontalPadding, 10),
                                child: content.children.last,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      consultationOffer.value = null;
      timer?.cancel();
      vibrationTimer?.cancel();
      final player = ringtonePlayer;
      ringtonePlayer = null;
      if (player != null) {
        player.stop();
        player.dispose();
      }
      _resetModalConsultaGuard();
      debugPrint('Modal de consulta cerrado');
    });

    debugPrint('showModalBottomSheet result = $result');
    return result;
  } catch (e, st) {
    timer?.cancel();
    vibrationTimer?.cancel();
    final player = ringtonePlayer;
    ringtonePlayer = null;
    if (player != null) {
      try {
        await player.stop();
      } catch (_) {}
      try {
        await player.dispose();
      } catch (_) {}
    }
    _resetModalConsultaGuard();
    debugPrint('Error en mostrarConsultaEntrante: $e');
    debugPrint('$st');

    if (context.mounted && !modalMostrado) {
      DocYaSnackbar.show(
        context,
        title: 'Error',
        message: 'No se pudo abrir la consulta entrante.',
        type: SnackType.error,
      );
    }
    return null;
  }
}

Widget _timerBadge(int segundosRestantes, {bool compact = false}) {
  return Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 12 : 14,
      vertical: compact ? 8 : 10,
    ),
    decoration: BoxDecoration(
      color: const Color(0xFFECFDF5),
      borderRadius: BorderRadius.circular(compact ? 14 : 16),
      border: Border.all(color: const Color(0xFFA7F3D0)),
    ),
    child: Column(
      children: [
        Text(
          '$segundosRestantes',
          style: GoogleFonts.manrope(
            color: const Color(0xFF065F46),
            fontWeight: FontWeight.w800,
            fontSize: compact ? 18 : 20,
          ),
        ),
        Text(
          'seg',
          style: GoogleFonts.manrope(
            color: const Color(0xFF047857),
            fontSize: compact ? 10 : 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

Widget _metricPill(IconData icon, String text, {bool compact = false}) {
  return Container(
    padding: EdgeInsets.symmetric(
      horizontal: compact ? 10 : 12,
      vertical: compact ? 8 : 10,
    ),
    decoration: BoxDecoration(
      color: const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(compact ? 14 : 16),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: const Color(0xFF14B8A6), size: compact ? 14 : 16),
        SizedBox(width: compact ? 6 : 8),
        Text(
          text,
          style: GoogleFonts.manrope(
            color: const Color(0xFF0F172A),
            fontSize: compact ? 11.5 : 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

Widget _resumenHonorarioEntrante({
  required int honorario,
  required int? montoPaciente,
  required bool esEfectivo,
  bool compact = false,
}) {
  final titleSize = compact ? 11.0 : 12.0;
  final amountSize = compact ? 16.0 : 18.0;

  Widget amount(String label, int amount, {bool highlight = false}) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.manrope(
                color: const Color(0xFF64748B),
                fontSize: titleSize,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '\$${_pesos(amount)}',
              style: GoogleFonts.manrope(
                color: highlight
                    ? const Color(0xFF047857)
                    : const Color(0xFF0F172A),
                fontSize: amountSize,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );

  return Container(
    width: double.infinity,
    padding: EdgeInsets.all(compact ? 10 : 12),
    decoration: BoxDecoration(
      color: const Color(0xFFECFDF5),
      borderRadius: BorderRadius.circular(compact ? 14 : 16),
      border: Border.all(color: const Color(0xFFA7F3D0)),
    ),
    child: Row(
      children: [
        if (esEfectivo && montoPaciente != null) ...[
          amount('Cobrar al paciente', montoPaciente),
          Container(
              width: 1,
              height: compact ? 36 : 40,
              color: const Color(0xFFA7F3D0)),
          SizedBox(width: compact ? 10 : 12),
        ],
        amount('Tu honorario neto', honorario, highlight: true),
      ],
    ),
  );
}

Widget _recordatorioDescartables(String motivo, {bool compact = false}) {
  final m = motivo.toLowerCase();
  final esInyectable = m.contains('inyec') ||
      m.contains('ampol') ||
      m.contains('im/sc') ||
      m.contains('intramuscul') ||
      m.contains('subcutan');
  final esCuracion = m.contains('curac') ||
      m.contains('herida') ||
      m.contains('apósito') ||
      m.contains('aposito');

  final String titulo;
  final List<String> items;

  if (esInyectable) {
    titulo = 'Llevá para la aplicación';
    items = [
      'Jeringa y aguja del calibre indicado',
      'Alcohol en gel y algodón',
      'Guantes descartables',
      'Bolsa para residuos patológicos',
    ];
  } else if (esCuracion) {
    titulo = 'Llevá para la curación';
    items = [
      'Gasas estériles y apósitos',
      'Suero fisiológico o agua oxigenada',
      'Cinta adhesiva (micropore o fixomull)',
      'Guantes descartables',
    ];
  } else {
    titulo = 'Chequeá tu equipo antes de salir';
    items = [
      'Kit básico de enfermería',
      'Guantes y descartables de rutina',
      'Materiales según el servicio solicitado',
    ];
  }

  return Container(
    margin: EdgeInsets.only(bottom: compact ? 8 : 10),
    padding: EdgeInsets.all(compact ? 12 : 14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBEB),
      borderRadius: BorderRadius.circular(compact ? 16 : 18),
      border: Border.all(color: const Color(0xFFFDE68A)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: compact ? 36 : 40,
          height: compact ? 36 : 40,
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(compact ? 12 : 14),
          ),
          child: Icon(
            PhosphorIconsRegular.firstAidKit,
            color: const Color(0xFFB45309),
            size: compact ? 18 : 20,
          ),
        ),
        SizedBox(width: compact ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: GoogleFonts.manrope(
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF78350F),
                  fontSize: compact ? 12 : 13,
                ),
              ),
              SizedBox(height: compact ? 4 : 6),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 4, right: 6),
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            color: Color(0xFFD97706),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          item,
                          style: GoogleFonts.manrope(
                            color: const Color(0xFF92400E),
                            fontSize: compact ? 11.5 : 12.5,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _motivoTile(String motivo, {bool compact = false}) {
  return _MotivoEntranteTile(motivo: motivo, compact: compact);
}

class _MotivoEntranteTile extends StatefulWidget {
  final String motivo;
  final bool compact;

  const _MotivoEntranteTile({required this.motivo, required this.compact});

  @override
  State<_MotivoEntranteTile> createState() => _MotivoEntranteTileState();
}

class _MotivoEntranteTileState extends State<_MotivoEntranteTile> {
  bool _expandido = false;

  @override
  Widget build(BuildContext context) {
    final esLargo = widget.motivo.length > 90;
    return InkWell(
      borderRadius: BorderRadius.circular(widget.compact ? 16 : 18),
      onTap: esLargo ? () => setState(() => _expandido = !_expandido) : null,
      child: Container(
        margin: EdgeInsets.only(bottom: widget.compact ? 8 : 10),
        padding: EdgeInsets.all(widget.compact ? 12 : 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(widget.compact ? 16 : 18),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: widget.compact ? 36 : 40,
            height: widget.compact ? 36 : 40,
            decoration: BoxDecoration(
              color: const Color(0xFFE7FAF7),
              borderRadius: BorderRadius.circular(widget.compact ? 12 : 14),
            ),
            child: Icon(PhosphorIconsRegular.heartbeat,
                color: const Color(0xFF14B8A6), size: widget.compact ? 18 : 20),
          ),
          SizedBox(width: widget.compact ? 10 : 12),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Motivo',
                  style: GoogleFonts.manrope(
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF0F172A),
                      fontSize: widget.compact ? 12 : 13)),
              SizedBox(height: widget.compact ? 2 : 4),
              Text(widget.motivo,
                  maxLines: _expandido || !esLargo ? null : 2,
                  overflow: _expandido || !esLargo
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                  style: GoogleFonts.manrope(
                      color: const Color(0xFF475569),
                      fontSize: widget.compact ? 12.5 : 13.5,
                      height: 1.35)),
              if (esLargo) ...[
                const SizedBox(height: 5),
                Text(_expandido ? 'Ver menos' : 'Ver motivo completo',
                    style: GoogleFonts.manrope(
                        color: const Color(0xFF14B8A6),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800)),
              ],
            ]),
          ),
          if (esLargo)
            Icon(
                _expandido
                    ? PhosphorIconsRegular.caretUp
                    : PhosphorIconsRegular.caretDown,
                color: const Color(0xFF14B8A6),
                size: 17),
        ]),
      ),
    );
  }
}

Widget _infoTile(IconData icon, String title, String value,
    {bool compact = false}) {
  return Container(
    margin: EdgeInsets.only(bottom: compact ? 8 : 10),
    padding: EdgeInsets.all(compact ? 12 : 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(compact ? 16 : 18),
      border: Border.all(color: const Color(0xFFE2E8F0)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: compact ? 36 : 40,
          height: compact ? 36 : 40,
          decoration: BoxDecoration(
            color: const Color(0xFFE7FAF7),
            borderRadius: BorderRadius.circular(compact ? 12 : 14),
          ),
          child: Icon(
            icon,
            color: const Color(0xFF14B8A6),
            size: compact ? 18 : 20,
          ),
        ),
        SizedBox(width: compact ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.manrope(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                  fontSize: compact ? 12 : 13,
                ),
              ),
              SizedBox(height: compact ? 2 : 4),
              Text(
                value,
                maxLines: compact ? 2 : 3,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.manrope(
                  color: const Color(0xFF475569),
                  fontSize: compact ? 12.5 : 13.5,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
