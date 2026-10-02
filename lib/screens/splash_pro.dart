import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../services/active_consultation_service.dart';
import '../services/consulta_navigation.dart';
import '../widgets/force_update_dialog.dart';
import 'home_menu.dart';
import 'login_screen_pro.dart';

class SplashPro extends StatefulWidget {
  const SplashPro({super.key});

  @override
  State<SplashPro> createState() => _SplashProState();
}

class _SplashProState extends State<SplashPro> {
  static const Duration _startupTimeout = Duration(seconds: 6);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
  }

  // ======================================================
  // 🔎 CHECK UPDATE (NO SE TOCA)
  // ======================================================
  Future<void> _checkUpdate() async {
    try {
      final info = await PackageInfo.fromPlatform();
      String version = info.version.trim();

      // Normalizar versión: "1.0" → "1.0.0"
      final parts = version.split('.');
      if (parts.length == 2) {
        version = "${parts[0]}.${parts[1]}.0";
      }

      final url = "$API_URL/app/check_update?version=$version&app=pro";
      final r = await http.get(Uri.parse(url)).timeout(_startupTimeout);

      if (r.statusCode != 200) {
        await _goNext();
        return;
      }

      final data = jsonDecode(r.body);

      if (data["force_update"] == true) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => ForceUpdateDialog(
            mensaje: (data["mensaje"] ??
                    "Necesitás actualizar DocYa Pro para continuar.")
                .toString(),
            urlAndroid: (data["url_android"] ?? "").toString(),
            urlIos: (data["url_ios"] ?? "").toString(),
          ),
        );
      } else {
        await _goNext();
      }
    } catch (e) {
      await _goNext();
    }
  }

  // ======================================================
  // 🚀 DECISIÓN: RESTAURAR CONSULTA O LOGIN
  // ======================================================
  Future<void> _goNext() async {
    final prefs = await SharedPreferences.getInstance();
    final medicoId = prefs.getString("medico_id") ?? "";
    final authToken = (prefs.getString("auth_token_medico") ?? "").trim();

    // Fuente unificada: recupera tanto domicilio como teleconsulta aunque el
    // proceso haya muerto antes de guardar consulta_activa_id localmente.
    if (medicoId.isNotEmpty) {
      await ActiveConsultationService.instance.refrescar(medicoId);
      final activa = ActiveConsultationService.instance.current;
      if (activa != null && activa.consultaId > 0) {
        await prefs.setString(
          "consulta_activa_id",
          activa.consultaId.toString(),
        );
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          buildActiveConsultationRoute(activa, medicoId: medicoId),
        );
        return;
      }
    }

    final consultaIdStr = prefs.getString("consulta_activa_id");

    if (consultaIdStr != null) {
      try {
        final consultaId = int.parse(consultaIdStr);

        final r = await http
            .get(
              Uri.parse("$API_URL/consultas/$consultaId"),
            )
            .timeout(_startupTimeout);

        if (r.statusCode == 200) {
          final data = jsonDecode(r.body);
          final estado = data["estado"];

          if (estado == "pendiente" ||
              estado == "aceptada" ||
              estado == "en_camino" ||
              estado == "en_domicilio" ||
              estado == "en_curso") {
            Navigator.pushReplacement(
              context,
              buildConsultaRoute(
                data: data,
                profesionalId: data["medico_id"].toString(),
              ),
            );
            return;
          }
        }

        // 🧹 Consulta inválida → limpiar
        await prefs.remove("consulta_activa_id");
      } catch (e) {
        await prefs.remove("consulta_activa_id");
      }
    }

    // La sesión del profesional se conserva entre aperturas de la app. Al
    // entrar al Home, InicioScreen reanuda la disponibilidad elegida y
    // actualiza la ubicación actual antes de participar en asignaciones.
    // No se inventa una sesión: el backend sigue validando el JWT en las
    // operaciones protegidas y el cierre de sesión manual sigue intacto.
    if (medicoId.isNotEmpty && authToken.isNotEmpty) {
      final nombre = (prefs.getString("medico_nombre") ?? "Profesional").trim();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeMenu(
            userId: medicoId,
            nombreUsuario: nombre.isEmpty ? "Profesional" : nombre,
          ),
        ),
      );
      return;
    }

    // 👉 LOGIN NORMAL
    Future.delayed(const Duration(milliseconds: 400), () {
      debugPrint("🧭 Splash pro: navegando a login");
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreenPro()),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: CircularProgressIndicator(color: Colors.white),
      ),
    );
  }
}
