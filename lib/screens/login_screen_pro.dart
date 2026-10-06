import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import '../widgets/docya_snackbar.dart';
import '../globals.dart';
import '../services/auth_service.dart';
import '../services/biometric_login_service.dart';
import '../services/active_consultation_service.dart';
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
  bool _biometricAvailable = false;
  bool _biometricConfigured = false;
  bool _rememberBiometric = false;
  final _auth = AuthService();
  final _biometricLogin = BiometricLoginService();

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
    _loadBiometricLoginOption();
  }

  Future<void> _loadBiometricLoginOption() async {
    if (!Platform.isAndroid) return;
    final available = await _biometricLogin.isAvailable();
    final configured = available && await _biometricLogin.hasSavedCredentials();
    if (!mounted) return;
    setState(() {
      _biometricAvailable = available;
      _biometricConfigured = configured;
      _rememberBiometric = configured;
    });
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
    String? fotoPerfil,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("auth_token_medico", token);
    await prefs.setString("medico_id", medicoId);
    await prefs.setString("medico_nombre", nombre);
    await prefs.setString("medico_tipo", tipo);
    if (fotoPerfil != null && fotoPerfil.trim().isNotEmpty) {
      await prefs.setString("medico_foto_perfil", fotoPerfil.trim());
    }
  }

  Future<bool> _restaurarConsultaActiva(String medicoId) async {
    try {
      await ActiveConsultationService.instance.refrescar(medicoId);
      final activa = ActiveConsultationService.instance.current;
      if (activa == null || activa.consultaId <= 0) return false;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        "consulta_activa_id",
        activa.consultaId.toString(),
      );

      if (!mounted) return true;

      Navigator.pushReplacement(
        context,
        buildActiveConsultationRoute(activa, medicoId: medicoId),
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
          body: jsonEncode(
              {"fcm_token": fcmToken, "platform": Platform.operatingSystem}),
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
      fotoPerfil: loginData["foto_perfil"]?.toString(),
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
    await _loginWithCredentials(_usuario.text.trim(), _password.text.trim(),
        saveBiometric: _biometricAvailable && _rememberBiometric);
  }

  Future<void> _submitWithBiometrics() async {
    if (_loading) return;
    setState(() => _loading = true);
    final authenticated = await _biometricLogin.authenticate();
    if (!mounted) return;
    if (!authenticated) {
      setState(() => _loading = false);
      return;
    }

    final credentials = await _biometricLogin.readCredentials();
    if (credentials == null) {
      setState(() {
        _loading = false;
        _biometricConfigured = false;
        _rememberBiometric = false;
      });
      return;
    }
    await _loginWithCredentials(credentials.$1, credentials.$2,
        saveBiometric: true, alreadyLoading: true);
  }

  Future<void> _loginWithCredentials(
    String username,
    String password, {
    required bool saveBiometric,
    bool alreadyLoading = false,
  }) async {
    if (!alreadyLoading) setState(() => _loading = true);
    debugPrint("🔐 Login pro: iniciando request");

    final loginData = await _auth.loginMedico(username, password);

    if (mounted) setState(() => _loading = false);
    debugPrint("🔐 Login pro: respuesta recibida ok=${loginData != null}");

    if (!mounted) return;

    if (loginData != null && loginData['status'] == 403) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CuentaEnRevisionScreen(
            email: username,
          ),
        ),
      );
      return;
    }

    if (loginData != null && loginData['ok'] != false) {
      if (Platform.isAndroid) {
        try {
          if (saveBiometric) {
            await _biometricLogin.saveCredentials(username, password);
          } else {
            await _biometricLogin.clearCredentials();
          }
          if (mounted) {
            setState(() {
              _biometricConfigured = saveBiometric;
              _rememberBiometric = saveBiometric;
            });
          }
        } catch (e) {
          debugPrint('No se pudo guardar el acceso biométrico: $e');
        }
      }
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
  // UI
  // ==================================================

  @override
  Widget build(BuildContext context) {
    const kPrimary = ProPalette.primary;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ProPalette.bgBase,
                  ProPalette.bgSurface,
                  ProPalette.bgDeep,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          const _LoginBackgroundDecoration(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  28,
                  24,
                  28,
                  28 + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: ConstrainedBox(
                  constraints:
                      BoxConstraints(minHeight: constraints.maxHeight - 52),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FadeTransition(
                          opacity: _fadeAnim,
                          child: SlideTransition(
                            position: _slideAnim,
                            child: Center(
                              child: Image.asset(
                                "assets/docyapro_definitivo.png",
                                width: 280,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 42),
                        Text(
                          "Iniciar sesión",
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMain,
                            fontWeight: FontWeight.w800,
                            fontSize: 31,
                            letterSpacing: -0.8,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Accedé a tus consultas, pacientes y\nherramientas clínicas.",
                          style: GoogleFonts.manrope(
                            color: ProPalette.textMuted,
                            fontSize: 17,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 36),
                        TextFormField(
                          controller: _usuario,
                          autocorrect: false,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          style: GoogleFonts.manrope(color: Colors.white),
                          decoration: _inputDecoration(
                            "Email, DNI o pasaporte",
                            PhosphorIconsRegular.envelopeSimple,
                          ),
                          validator: (v) => (v == null || v.isEmpty)
                              ? 'Ingresá tu email o documento'
                              : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _password,
                          obscureText: !_showPassword,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _loading ? null : _submit(),
                          style: GoogleFonts.manrope(color: Colors.white),
                          decoration: _inputDecoration(
                            "Contraseña",
                            PhosphorIconsRegular.lockKey,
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
                        if (_biometricAvailable) ...[
                          const SizedBox(height: 8),
                          CheckboxListTile(
                            value: _rememberBiometric,
                            onChanged: _loading
                                ? null
                                : (value) => setState(
                                      () => _rememberBiometric = value ?? false,
                                    ),
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: ProPalette.primary,
                            title: Text(
                              'Recordar acceso con huella en este dispositivo',
                              style: GoogleFonts.manrope(
                                color: ProPalette.textMuted,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                        if (_biometricConfigured) ...[
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            onPressed: _loading ? null : _submitWithBiometrics,
                            icon: const Icon(Icons.fingerprint_rounded),
                            label: Text(
                              'Ingresar con huella',
                              style: GoogleFonts.manrope(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: ProPalette.primary,
                              minimumSize: const Size(double.infinity, 52),
                              side: BorderSide(
                                color: ProPalette.primary.withOpacity(0.55),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                          ),
                        ],
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _recuperarContrasena,
                            style: TextButton.styleFrom(
                              foregroundColor: ProPalette.primary,
                              padding:
                                  const EdgeInsets.only(top: 10, bottom: 12),
                            ),
                            child: Text(
                              "¿Olvidaste tu contraseña?",
                              style: GoogleFonts.manrope(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        _buildLoginButton(kPrimary),
                        const SizedBox(height: 24),
                        const _LoginDivider(),
                        const SizedBox(height: 24),
                        _buildGoogleButton(),
                        if (Platform.isIOS) ...[
                          const SizedBox(height: 12),
                          _buildAppleButton(),
                        ],
                        const SizedBox(height: 18),
                        _registerLink(context),
                        const SizedBox(height: 30),
                        Center(
                          child: Text(
                            "DocYa Pro · Profesionales a domicilio",
                            style: GoogleFonts.manrope(
                              color: Colors.white38,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
        hintText: label,
        hintStyle: GoogleFonts.manrope(
          color: ProPalette.textMuted.withOpacity(0.72),
          fontSize: 16,
        ),
        prefixIcon: Icon(icon, color: ProPalette.primary, size: 25),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: ProPalette.bgSurface.withOpacity(0.84),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: BorderSide(color: ProPalette.primary.withOpacity(0.24)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: ProPalette.primary, width: 1.8),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: Color(0xFFFF6B6B)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: Color(0xFFFF6B6B), width: 1.8),
        ),
      );

  Widget _buildLoginButton([Color kPrimary = const Color(0xFF14B8A6)]) =>
      GestureDetector(
        onTap: _loading ? null : _submit,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          height: 58,
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: const LinearGradient(
              colors: [ProPalette.accent, ProPalette.secondary],
            ),
            boxShadow: [
              BoxShadow(
                color: ProPalette.primary.withOpacity(0.28),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Center(
            child: _loading
                ? const CircularProgressIndicator(
                    color: Colors.white, strokeWidth: 2)
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "Ingresar",
                        style: GoogleFonts.manrope(
                          color: ProPalette.bgBase,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Icon(
                        Icons.arrow_forward_rounded,
                        color: ProPalette.bgBase,
                        size: 28,
                      ),
                    ],
                  ),
          ),
        ),
      );

  Widget _buildGoogleButton() => OutlinedButton(
        onPressed: _loading ? null : _submitGoogle,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 58),
          side: BorderSide(color: ProPalette.primary.withOpacity(0.42)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          backgroundColor: ProPalette.bgSurface.withOpacity(0.82),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset("assets/google_logo.png", height: 20),
            const SizedBox(width: 10),
            Text(
              "Continuar con Google",
              style: GoogleFonts.manrope(
                color: ProPalette.textMain,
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
          minimumSize: const Size(double.infinity, 58),
          side: BorderSide(color: ProPalette.primary.withOpacity(0.42)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          backgroundColor: ProPalette.bgSurface.withOpacity(0.82),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const FaIcon(FontAwesomeIcons.apple, color: Colors.white, size: 22),
            const SizedBox(width: 10),
            Text(
              "Continuar con Apple",
              style: GoogleFonts.manrope(
                color: ProPalette.textMain,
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

class _LoginDivider extends StatelessWidget {
  const _LoginDivider();

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Divider(color: ProPalette.primary.withOpacity(0.32))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'o',
              style: GoogleFonts.manrope(
                color: ProPalette.textMuted,
                fontSize: 18,
              ),
            ),
          ),
          Expanded(child: Divider(color: ProPalette.primary.withOpacity(0.32))),
        ],
      );
}

class _LoginBackgroundDecoration extends StatelessWidget {
  const _LoginBackgroundDecoration();

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(
          children: [
            Positioned(
              top: -180,
              right: -210,
              child: _orb(470, ProPalette.primary, 0.13),
            ),
            Positioned(
              top: 180,
              right: -265,
              child: _orb(500, ProPalette.secondary, 0.10),
            ),
            Positioned(
              bottom: -270,
              left: -220,
              child: _orb(520, ProPalette.accent, 0.08),
            ),
          ],
        ),
      );

  Widget _orb(double size, Color color, double opacity) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(opacity),
        ),
      );
}
