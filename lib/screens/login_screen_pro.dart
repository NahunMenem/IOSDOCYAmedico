import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:local_auth/local_auth.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../widgets/docya_snackbar.dart';
import '../globals.dart';
import '../services/auth_service.dart';
import '../services/consulta_navigation.dart';
import 'cuenta_en_revision_screen.dart';
import 'register_screen_pro.dart';
import 'home_menu.dart';
import 'firma_digital_screen.dart';
import '../widgets/pro_ui.dart';

// ==================================================
// LOGIN SCREEN PRO — FIX SESIÓN iOS SAFE (COMPLETO)
// ==================================================

class LoginScreenPro extends StatefulWidget {
  const LoginScreenPro({super.key});

  @override
  State<LoginScreenPro> createState() => _LoginScreenProState();
}

class _LoginScreenProState extends State<LoginScreenPro>
    with SingleTickerProviderStateMixin {
  final _usuario = TextEditingController();
  final _password = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _loading = false;
  bool _showPassword = false;
  bool _faceIdAvailable = false;
  final _auth = AuthService();
  final _localAuth = LocalAuthentication();

  late AnimationController _controller;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  // ==================================================
  // INIT / DISPOSE (SIN CAMBIOS)
  // ==================================================

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _controller.forward();
    _checkFaceIdAvailability();
  }

  @override
  void dispose() {
    _controller.dispose();
    _usuario.dispose();
    _password.dispose();
    super.dispose();
  }

  // ==================================================
  // 🔐 PERSISTENCIA (AGREGADO – NO SE BORRA NADA)
  // ==================================================

  /// 👉 NUEVO (clave para iOS)
  Future<void> _saveSesionCompleta({
    required String token,
    required String medicoId,
    required String nombre,
    String tipo = "medico",
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("auth_token_medico", token);
    await prefs.setString("medico_id", medicoId);
    await prefs.setString("medico_nombre", nombre);
    await prefs.setString("medico_tipo", tipo);
  }

  Future<void> _checkFaceIdAvailability() async {
    if (!Platform.isIOS) return;

    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      final biometrics = await _localAuth.getAvailableBiometrics();

      if (!mounted) return;
      setState(() {
        _faceIdAvailable =
            supported && canCheck && biometrics.contains(BiometricType.face);
      });
    } catch (e) {
      debugPrint("⚠️ Face ID no disponible: $e");
    }
  }

  Future<bool> _restaurarConsultaActiva(String medicoId) async {
    try {
      final res = await http.get(
        Uri.parse("$API_URL/consultas/asignadas/$medicoId"),
      );

      if (res.statusCode != 200) return false;

      final body = jsonDecode(res.body);
      final data = body["consulta"] ?? body;
      if (data == null || data["id"] == null) return false;

      final estado = data["estado"]?.toString() ?? "";
      if (!{
        "pendiente",
        "aceptada",
        "en_camino",
        "en_domicilio",
        "en_curso",
      }.contains(estado)) {
        return false;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString("consulta_activa_id", data["id"].toString());

      if (!mounted) return true;

      Navigator.pushReplacement(
        context,
        buildConsultaRoute(data: data, profesionalId: medicoId),
      );
      return true;
    } catch (e) {
      debugPrint("⚠️ Error restaurando consulta activa del médico: $e");
      return false;
    }
  }

  // ==================================================
  // 🔔 FCM (SIN CAMBIOS)
  // ==================================================

  Future<void> _enviarFcmTokenAlBackend(String medicoId) async {
    try {
      String? fcmToken = await FirebaseMessaging.instance.getToken();
      if (fcmToken != null) {
        final url = Uri.parse("$API_URL/medicos/$medicoId/fcm_token");
        await http.post(
          url,
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"fcm_token": fcmToken, "platform": Platform.operatingSystem}),
        );
      }
    } catch (e) {
      debugPrint("⚠️ Error FCM: $e");
    }
  }

  // ==================================================
  // 🔥 SUBMIT LOGIN (MISMO FLUJO + FIX)
  // ==================================================

  Future<void> _finishSuccessfulLogin(Map<String, dynamic> loginData) async {
    final medicoId = loginData["medico_id"].toString();
    final nombre = loginData["full_name"];
    final tipo = loginData["tipo"]?.toString() ?? "medico";
    final token = loginData["access_token"];

    await _saveSesionCompleta(
      token: token,
      medicoId: medicoId,
      nombre: nombre,
      tipo: tipo,
    );

    await _enviarFcmTokenAlBackend(medicoId);

    DocYaSnackbar.show(
      context,
      title: "✅ Bienvenido",
      message: "Hola $nombre, inicio de sesión exitoso.",
    );

    if (tipo == "medico") {
      try {
        final prefs = await SharedPreferences.getInstance();
        final res = await http.get(Uri.parse("$API_URL/auth/medico/$medicoId"));

        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          final firmaUrl = data["firma_url"]?.toString() ?? "";

          if (firmaUrl.isEmpty) {
            await prefs.remove("tiene_firma_$medicoId");
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      FirmaDigitalScreen(medicoId: int.parse(medicoId)),
                ),
              );
            });
            return;
          }

          await prefs.setBool("tiene_firma_$medicoId", true);
        }
      } catch (e) {
        debugPrint("⚠️ Error al verificar firma: $e");
      }
    }

    final restauroConsulta = await _restaurarConsultaActiva(medicoId);
    if (!mounted || restauroConsulta) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => HomeMenu(
            userId: medicoId,
            nombreUsuario: nombre,
          ),
        ),
      );
    });
  }

  void _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    debugPrint("🔐 Login pro: iniciando request");

    final loginData =
        await _auth.loginMedico(_usuario.text.trim(), _password.text.trim());

    setState(() => _loading = false);
    debugPrint("🔐 Login pro: respuesta recibida ok=${loginData != null}");

    if (!mounted) return;

    if (loginData != null && loginData['status'] == 403) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CuentaEnRevisionScreen(
            email: _usuario.text.trim(),
          ),
        ),
      );
      return;
    }

    if (loginData != null && loginData['ok'] != false) {
      await _finishSuccessfulLogin(loginData);
    } else {
      DocYaSnackbar.show(
        context,
        title: "⚠️ Error",
        message:
            "No se pudo iniciar sesión. Verificá tus datos o intentá nuevamente en unos segundos.",
        type: SnackType.error,
      );
    }
  }

  Future<void> _submitGoogle() async {
    setState(() => _loading = true);
    final loginData = await _auth.loginMedicoWithGoogle();
    setState(() => _loading = false);

    if (!mounted || loginData == null) return;

    if (loginData["ok"] != true) {
      DocYaSnackbar.show(
        context,
        title: "Google no disponible",
        message: loginData["detail"] ?? "No se pudo iniciar sesión con Google.",
        type: SnackType.error,
      );
      return;
    }

    if (loginData["perfil_completo"] != true) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RegisterScreenPro(googleAuthData: loginData),
        ),
      );
      return;
    }

    if (loginData["validado"] != true ||
        loginData["matricula_validada"] != true) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CuentaEnRevisionScreen(
            nombre: loginData["full_name"]?.toString(),
            email: loginData["email"]?.toString(),
          ),
        ),
      );
      return;
    }

    await _finishSuccessfulLogin(loginData);
  }

  Future<void> _submitApple() async {
    setState(() => _loading = true);
    final loginData = await _auth.loginMedicoWithApple();
    setState(() => _loading = false);

    if (!mounted || loginData == null) return;

    if (loginData["ok"] != true) {
      DocYaSnackbar.show(
        context,
        title: "Apple no disponible",
        message: loginData["detail"] ?? "No se pudo iniciar sesión con Apple.",
        type: SnackType.error,
      );
      return;
    }

    if (loginData["perfil_completo"] != true) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => RegisterScreenPro(googleAuthData: loginData),
        ),
      );
      return;
    }

    if (loginData["validado"] != true ||
        loginData["matricula_validada"] != true) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CuentaEnRevisionScreen(
            nombre: loginData["full_name"]?.toString(),
            email: loginData["email"]?.toString(),
          ),
        ),
      );
      return;
    }

    await _finishSuccessfulLogin(loginData);
  }

  Future<void> _submitFaceId() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("auth_token_medico") ?? "";
    final medicoId = prefs.getString("medico_id") ?? "";
    final nombre = prefs.getString("medico_nombre") ?? "Profesional";
    final tipo = prefs.getString("medico_tipo") ?? "medico";

    if (token.isEmpty || medicoId.isEmpty) {
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: "Face ID no configurado",
        message: "Primero iniciá sesión una vez con tus datos.",
        type: SnackType.warning,
      );
      return;
    }

    try {
      setState(() => _loading = true);
      final authenticated = await _localAuth.authenticate(
        localizedReason: "Usá Face ID para ingresar a DocYa Pro.",
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
      setState(() => _loading = false);

      if (!mounted || !authenticated) return;

      await _finishSuccessfulLogin({
        "access_token": token,
        "medico_id": medicoId,
        "full_name": nombre,
        "tipo": tipo,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      DocYaSnackbar.show(
        context,
        title: "Face ID no disponible",
        message: "No se pudo validar tu identidad con Face ID.",
        type: SnackType.error,
      );
    }
  }

  // ==================================================
  // 🔑 RECUPERAR CONTRASEÑA (SIN CAMBIOS)
  // ==================================================

  void _recuperarContrasena() async {
    final identificadorController = TextEditingController();
    bool cargando = false;

    await showDialog(
      context: context,
      barrierDismissible: !cargando,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setStateDialog) => AlertDialog(
            backgroundColor: const Color(0xFF203A43),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text("🔑 Recuperar contraseña",
                style: TextStyle(color: Colors.white)),
            content: TextField(
              controller: identificadorController,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                hintText: "Ingresá tu email o DNI / Pasaporte",
                hintStyle: TextStyle(color: Colors.white54),
              ),
            ),
            actions: [
              TextButton(
                onPressed: cargando ? null : () => Navigator.pop(ctx),
                child: const Text("Cancelar",
                    style: TextStyle(color: Colors.white54)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF14B8A6)),
                onPressed: cargando
                    ? null
                    : () async {
                        setStateDialog(() => cargando = true);
                        try {
                          final res = await http.post(
                            Uri.parse("$API_URL/auth/forgot_password"),
                            headers: {"Content-Type": "application/json"},
                            body: jsonEncode({
                              "identificador":
                                  identificadorController.text.trim()
                            }),
                          );

                          Navigator.pop(ctx);

                          if (res.statusCode == 200) {
                            final data = jsonDecode(res.body);
                            DocYaSnackbar.show(
                              context,
                              title: "📩 Email enviado",
                              message: data["message"] ??
                                  "Enviamos un correo con las instrucciones.",
                              type: SnackType.success,
                            );
                          } else {
                            final data = jsonDecode(res.body);
                            DocYaSnackbar.show(
                              context,
                              title: "⚠️ Error",
                              message: data["detail"] ??
                                  "No se encontró ningún usuario.",
                              type: SnackType.error,
                            );
                          }
                        } catch (_) {
                          Navigator.pop(ctx);
                        }
                      },
                child: cargando
                    ? const CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2)
                    : const Text("Enviar",
                        style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==================================================
  // UI (100% IGUAL A TU ORIGINAL)
  // ==================================================

  @override
  Widget build(BuildContext context) {
    const kPrimary = Color(0xFF14B8A6);

    return Scaffold(
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF0F2027),
                  Color(0xFF203A43),
                  Color(0xFF2C5364),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  const SizedBox(height: 60),
                  FadeTransition(
                    opacity: _fadeAnim,
                    child: SlideTransition(
                      position: _slideAnim,
                      child: Image.asset(
                        "assets/DOCYAPROBLANCO.png",
                        height: 120,
                      ),
                    ),
                  ),
                  const SizedBox(height: 50),
                  _glassContainer(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "Iniciar sesión",
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMain,
                              fontWeight: FontWeight.w800,
                              fontSize: 24,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            "Accedé a tus consultas, pacientes y herramientas clínicas.",
                            style: GoogleFonts.manrope(
                              color: ProPalette.textMuted,
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 22),
                          TextFormField(
                            controller: _usuario,
                            style: GoogleFonts.manrope(color: Colors.white),
                            decoration: _inputDecoration(
                              "Email o DNI / Pasaporte",
                              PhosphorIconsRegular.identificationCard,
                            ),
                            validator: (v) => (v == null || v.isEmpty)
                                ? 'Ingresá tu email o documento'
                                : null,
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _password,
                            obscureText: !_showPassword,
                            style: GoogleFonts.manrope(color: Colors.white),
                            decoration: _inputDecoration(
                              "Contraseña",
                              PhosphorIconsRegular.lock,
                              suffixIcon: IconButton(
                                onPressed: () {
                                  setState(() {
                                    _showPassword = !_showPassword;
                                  });
                                },
                                icon: Icon(
                                  _showPassword
                                      ? PhosphorIconsRegular.eyeSlash
                                      : PhosphorIconsRegular.eye,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                            validator: (v) => (v == null || v.length < 6)
                                ? 'Mínimo 6 caracteres'
                                : null,
                          ),
                          const SizedBox(height: 10),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _recuperarContrasena,
                              child: const Text(
                                "¿Olvidaste tu contraseña?",
                                style: TextStyle(
                                  color: Colors.white70,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          _buildLoginButton(kPrimary),
                          if (_faceIdAvailable) ...[
                            const SizedBox(height: 12),
                            _buildFaceIdButton(),
                          ],
                          const SizedBox(height: 14),
                          _buildGoogleButton(),
                          if (Platform.isIOS) ...[
                            const SizedBox(height: 12),
                            _buildAppleButton(),
                          ],
                          const SizedBox(height: 18),
                          _registerLink(context),
                        ],
                      ),
                    ),
                  ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.3),
                  const SizedBox(height: 40),
                  Text(
                    "DocYa Pro © 2025 – Profesionales a domicilio",
                    style: GoogleFonts.manrope(
                        color: Colors.white54, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(
    String label,
    IconData icon, {
    Widget? suffixIcon,
  }) =>
      InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.manrope(color: Colors.white70),
        prefixIcon: Icon(icon, color: ProPalette.primary),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: ProPalette.primary, width: 1.8),
        ),
      );

  Widget _glassContainer({required Widget child}) => ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
            ),
            child: child,
          ),
        ),
      );

  Widget _buildLoginButton([Color kPrimary = const Color(0xFF14B8A6)]) =>
      GestureDetector(
        onTap: _loading ? null : _submit,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: 54,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [Color(0xFF14B8A6), Color(0xFF08303B)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF14B8A6).withOpacity(0.22),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Center(
            child: _loading
                ? const CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2)
                : Text(
                    "Ingresar",
                    style: GoogleFonts.manrope(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
          ),
        ),
      );

  Widget _buildFaceIdButton() => OutlinedButton(
        onPressed: _loading ? null : _submitFaceId,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 54),
          side: BorderSide(color: ProPalette.primary.withOpacity(0.45)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          backgroundColor: ProPalette.primary.withOpacity(0.08),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(PhosphorIconsRegular.fingerprint,
                color: ProPalette.primary, size: 22),
            const SizedBox(width: 10),
            Text(
              "Ingresar con Face ID",
              style: GoogleFonts.manrope(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      );

  Widget _buildGoogleButton() => OutlinedButton(
        onPressed: _loading ? null : _submitGoogle,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 54),
          side: BorderSide(color: Colors.white.withOpacity(0.16)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          backgroundColor: Colors.white.withOpacity(0.04),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset("assets/google_logo.png", height: 20),
            const SizedBox(width: 10),
            Text(
              "Continuar con Google",
              style: GoogleFonts.manrope(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      );

  Widget _buildAppleButton() => OutlinedButton(
        onPressed: _loading ? null : _submitApple,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 54),
          side: BorderSide(color: Colors.white.withOpacity(0.16)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          backgroundColor: Colors.white.withOpacity(0.04),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const FaIcon(FontAwesomeIcons.apple, color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Text(
              "Continuar con Apple",
              style: GoogleFonts.manrope(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      );

  Widget _registerLink(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            "¿No tenés cuenta?",
            style: GoogleFonts.manrope(color: Colors.white70),
          ),
          TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RegisterScreenPro()),
            ),
            child: Text(
              "Registrate",
              style: GoogleFonts.manrope(
                color: const Color(0xFF14B8A6),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      );
}
