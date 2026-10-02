import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:country_picker/country_picker.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_places_flutter/google_places_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../services/auth_service.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'cuenta_en_revision_screen.dart';
import 'terminos_screen.dart';

const kProGoogleApiKey = "AIzaSyDVv_barlVwHJTgLF66dP4ESUffCBuS3uA";

class RegisterScreenPro extends StatefulWidget {
  final Map<String, dynamic>? googleAuthData;

  const RegisterScreenPro({
    super.key,
    this.googleAuthData,
  });

  @override
  State<RegisterScreenPro> createState() => _RegisterScreenProState();
}

class _RegisterScreenProState extends State<RegisterScreenPro> {
  final _formKey = GlobalKey<FormState>();
  final picker = ImagePicker();
  final _auth = AuthService();

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _matricula = TextEditingController();
  final _especialidad = TextEditingController();
  final _phone = TextEditingController();
  final _numeroDocumento = TextEditingController();
  final _direccion = TextEditingController();
  final _direccionFocus = FocusNode();

  bool _aceptaCondiciones = false;
  bool _loading = false;
  String? _error;
  String _tipo = 'Medico';
  String _tipoDocumento = 'dni';
  Country _country = CountryService().getAll().firstWhere(
        (country) => country.countryCode == 'AR',
      );

  String? _fotoPerfil;
  String? _fotoDniFrente;
  String? _fotoDniDorso;
  String? _selfieDni;

  bool get _isGoogleMode => widget.googleAuthData != null;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _matricula.dispose();
    _especialidad.dispose();
    _phone.dispose();
    _numeroDocumento.dispose();
    _direccion.dispose();
    _direccionFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final googleData = widget.googleAuthData;
    if (googleData != null) {
      _name.text = (googleData['full_name'] ?? '').toString();
      _email.text = (googleData['email'] ?? '').toString();
      final tipo = (googleData['tipo'] ?? '').toString().trim().toLowerCase();
      if (tipo == 'enfermero') {
        _tipo = 'Enfermero';
      }
    }
  }

  Future<void> _pickImageAsBase64(void Function(String) callback) async {
    final XFile? img = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
    );

    if (img == null) return;

    final bytes = await img.readAsBytes();
    final base64Str = base64Encode(bytes);
    final mime = img.mimeType ?? 'image/jpeg';
    final base64Image = 'data:$mime;base64,$base64Str';

    setState(() => callback(base64Image));

    if (!mounted) return;
    DocYaSnackbar.show(
      context,
      title: 'Imagen cargada',
      message: 'La imagen se adjunto correctamente.',
    );
  }

  String get _telefonoCompleto {
    final digits = _phone.text.replaceAll(RegExp(r'[^0-9]'), '');
    return '+${_country.phoneCode}$digits';
  }

  bool _telefonoValido(String value) {
    return RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(value);
  }

  InputDecoration _inputStyle(String label, IconData icon) => InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.manrope(color: Colors.white70),
        prefixIcon: Icon(icon, color: ProPalette.primary),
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
          borderSide: const BorderSide(color: ProPalette.primary, width: 2),
        ),
      );

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_isGoogleMode && _password.text.trim().length < 6) {
      setState(
          () => _error = 'La contraseña debe tener al menos 6 caracteres.');
      return;
    }

    if (!_isGoogleMode && _password.text != _confirm.text) {
      setState(() => _error = 'Las contraseñas no coinciden.');
      return;
    }

    if (_direccion.text.trim().isEmpty) {
      setState(() => _error = 'Ingresa tu dirección profesional.');
      return;
    }

    if (!_aceptaCondiciones) {
      setState(() => _error = 'Debes aceptar los terminos y condiciones.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final telefonoCompleto = _telefonoCompleto;
    if (!_telefonoValido(telefonoCompleto)) {
      setState(() => _error = 'Ingresa un telefono internacional valido.');
      return;
    }

    final resp = _isGoogleMode
        ? await _auth.completeMedicoProfile(
            medicoId: int.parse(widget.googleAuthData!['medico_id'].toString()),
            tipo: _tipo.toLowerCase(),
            tipoDocumento: _tipoDocumento,
            numeroDocumento: _numeroDocumento.text.trim(),
            matricula: _matricula.text.trim(),
            especialidad: _especialidad.text.trim().isEmpty
                ? null
                : _especialidad.text.trim(),
            telefono: telefonoCompleto,
            direccion: _direccion.text.trim(),
            fotoDniFrente: _fotoDniFrente ?? '',
            fotoDniDorso: _fotoDniDorso ?? '',
            selfieDni: _selfieDni ?? '',
            aceptaTerminos: _aceptaCondiciones,
          )
        : await _auth.registerMedico(
            name: _name.text.trim(),
            email: _email.text.trim(),
            password: _password.text.trim(),
            matricula: _matricula.text.trim(),
            especialidad: _especialidad.text.trim().isEmpty
                ? null
                : _especialidad.text.trim(),
            telefono: telefonoCompleto,
            dni: _tipoDocumento == 'dni' ? _numeroDocumento.text.trim() : null,
            tipoDocumento: _tipoDocumento,
            numeroDocumento: _numeroDocumento.text.trim(),
            direccion: _direccion.text.trim(),
            aceptaTerminos: _aceptaCondiciones,
            tipo: _tipo.toLowerCase(),
            fotoPerfil: _fotoPerfil,
            fotoDniFrente: _fotoDniFrente,
            fotoDniDorso: _fotoDniDorso,
            selfieDni: _selfieDni,
          );

    setState(() => _loading = false);
    if (!mounted) return;

    if (resp['ok'] == true) {
      if (_isGoogleMode) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => CuentaEnRevisionScreen(
              nombre: _name.text.trim(),
              email: _email.text.trim(),
            ),
          ),
          (route) => false,
        );
        return;
      }

      DocYaSnackbar.show(
        context,
        title: 'Registro exitoso',
        message: 'Revisa tu correo para activar tu cuenta.',
      );
      Navigator.pop(context);
    } else {
      DocYaSnackbar.show(
        context,
        title: 'Error',
        message: resp['detail'] ?? 'No se pudo registrar.',
        type: SnackType.error,
      );
    }
  }

  Future<void> _submitGoogle() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final loginData = await _auth.loginMedicoWithGoogle();

    setState(() => _loading = false);
    if (!mounted || loginData == null) return;

    if (loginData['ok'] != true) {
      DocYaSnackbar.show(
        context,
        title: 'Google no disponible',
        message: loginData['detail'] ?? 'No se pudo continuar con Google.',
        type: SnackType.error,
      );
      return;
    }

    if (loginData['perfil_completo'] != true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => RegisterScreenPro(googleAuthData: loginData),
        ),
      );
      return;
    }

    if (loginData['validado'] != true ||
        loginData['matricula_validada'] != true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => CuentaEnRevisionScreen(
            nombre: loginData['full_name']?.toString(),
            email: loginData['email']?.toString(),
          ),
        ),
      );
      return;
    }

    DocYaSnackbar.show(
      context,
      title: 'Cuenta ya registrada',
      message: 'Ingresá desde la pantalla de inicio con Google.',
      type: SnackType.info,
    );
  }

  Future<void> _submitApple() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final loginData = await _auth.loginMedicoWithApple();

    setState(() => _loading = false);
    if (!mounted || loginData == null) return;

    if (loginData['ok'] != true) {
      DocYaSnackbar.show(
        context,
        title: 'Apple no disponible',
        message: loginData['detail'] ?? 'No se pudo continuar con Apple.',
        type: SnackType.error,
      );
      return;
    }

    if (loginData['perfil_completo'] != true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => RegisterScreenPro(googleAuthData: loginData),
        ),
      );
      return;
    }

    if (loginData['validado'] != true ||
        loginData['matricula_validada'] != true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => CuentaEnRevisionScreen(
            nombre: loginData['full_name']?.toString(),
            email: loginData['email']?.toString(),
          ),
        ),
      );
      return;
    }

    DocYaSnackbar.show(
      context,
      title: 'Cuenta ya registrada',
      message: 'Ingresá desde la pantalla de inicio con Apple.',
      type: SnackType.info,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      body: ProBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child:
                      Image.asset('assets/docyapro_definitivo.png', height: 90)
                          .animate()
                          .fadeIn(duration: 600.ms)
                          .slideY(begin: -0.3),
                ),
                const SizedBox(height: 18),
                ProHeroCard(
                  icon: PhosphorIconsRegular.userPlus,
                  eyebrow:
                      _isGoogleMode ? 'Completar perfil' : 'Alta profesional',
                  title: _isGoogleMode
                      ? 'Completa tu perfil profesional'
                      : 'Registrate en DocYa Pro',
                  subtitle: _isGoogleMode
                      ? 'Ya validamos tu cuenta con Google. Ahora necesitamos tu documentación profesional para habilitarla.'
                      : 'La opción más simple es registrarte con Google. Si preferís, también podés completar el formulario manual.',
                ).animate().fadeIn(duration: 450.ms).slideY(begin: 0.08),
                const SizedBox(height: 18),
                if (!_isGoogleMode) ...[
                  _glass(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ProEyebrow(text: 'Registro rápido'),
                        const SizedBox(height: 10),
                        Text(
                          'Empezá con Google o Apple y después completá solo tu información profesional obligatoria.',
                          style: GoogleFonts.manrope(
                            color: Colors.white.withOpacity(0.84),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _googleButton(),
                        if (Platform.isIOS) ...[
                          const SizedBox(height: 10),
                          _appleButton(),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                _glass(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ProEyebrow(text: 'Datos personales'),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _tipo,
                          decoration: _inputStyle(
                            'Tipo de profesional',
                            PhosphorIconsRegular.stethoscope,
                          ),
                          dropdownColor: const Color(0xFF203A43),
                          style: GoogleFonts.manrope(color: Colors.white),
                          items: const [
                            DropdownMenuItem(
                              value: 'Medico',
                              child: Text('Medico'),
                            ),
                            DropdownMenuItem(
                              value: 'Enfermero',
                              child: Text('Enfermero'),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _tipo = v ?? 'Medico'),
                        ),
                        const SizedBox(height: 16),
                        _field(_name, 'Nombre y apellido',
                            PhosphorIconsRegular.user),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _tipoDocumento,
                          decoration: _inputStyle(
                            'Tipo de documento',
                            PhosphorIconsRegular.identificationCard,
                          ),
                          dropdownColor: const Color(0xFF203A43),
                          style: GoogleFonts.manrope(color: Colors.white),
                          items: const [
                            DropdownMenuItem(value: 'dni', child: Text('DNI')),
                            DropdownMenuItem(
                              value: 'pasaporte',
                              child: Text('Pasaporte'),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _tipoDocumento = v ?? 'dni'),
                        ),
                        const SizedBox(height: 14),
                        _field(
                          _numeroDocumento,
                          _tipoDocumento == 'dni'
                              ? 'Numero de DNI'
                              : 'Numero de pasaporte',
                          PhosphorIconsRegular.identificationCard,
                        ),
                        _field(
                          _matricula,
                          'Matricula profesional',
                          PhosphorIconsRegular.identificationCard,
                        ),
                        _field(
                          _especialidad,
                          'Especialidad opcional',
                          PhosphorIconsRegular.stethoscope,
                          required: false,
                        ),
                        _field(
                          _phone,
                          'Telefono internacional',
                          PhosphorIconsRegular.phone,
                          keyboardType: TextInputType.phone,
                          prefix: InkWell(
                            onTap: () {
                              showCountryPicker(
                                context: context,
                                showPhoneCode: true,
                                onSelect: (country) =>
                                    setState(() => _country = country),
                              );
                            },
                            child: Container(
                              width: 96,
                              alignment: Alignment.center,
                              child: Text(
                                '${_country.flagEmoji} +${_country.phoneCode}',
                                style: GoogleFonts.manrope(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: GooglePlaceAutoCompleteTextField(
                            textEditingController: _direccion,
                            googleAPIKey: kProGoogleApiKey,
                            focusNode: _direccionFocus,
                            debounceTime: 500,
                            isLatLngRequired: false,
                            textStyle: GoogleFonts.manrope(
                              color: Colors.white,
                            ),
                            itemClick: (prediction) {
                              _direccion.text = prediction.description ?? '';
                              _direccion.selection = TextSelection.fromPosition(
                                TextPosition(offset: _direccion.text.length),
                              );
                              _direccionFocus.requestFocus();
                            },
                            getPlaceDetailWithLatLng: (_) {},
                            itemBuilder: (context, index, prediction) {
                              return ListTile(
                                dense: true,
                                leading: const Icon(Icons.location_on_outlined),
                                title: Text(prediction.description ?? ''),
                              );
                            },
                            seperatedBuilder: const Divider(height: 1),
                            boxDecoration: BoxDecoration(
                              border: Border.all(color: Colors.white24),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            inputDecoration: _inputStyle(
                              'Direccion profesional',
                              PhosphorIconsRegular.mapPin,
                            ).copyWith(
                              hintText: 'Ej: Av. Santa Fe 1234, piso 4, CABA',
                            ),
                          ),
                        ),
                        _field(
                          _email,
                          'Correo electronico',
                          PhosphorIconsRegular.envelopeSimple,
                          enabled: !_isGoogleMode,
                        ),
                        if (!_isGoogleMode)
                          _field(
                            _password,
                            'Contrasena',
                            PhosphorIconsRegular.lock,
                            obscure: true,
                          ),
                        if (!_isGoogleMode)
                          _field(
                            _confirm,
                            'Confirmar contrasena',
                            PhosphorIconsRegular.checkCircle,
                            obscure: true,
                          ),
                        const SizedBox(height: 18),
                        const ProEyebrow(text: 'Documentacion'),
                        const SizedBox(height: 14),
                        _uploadButton(
                          'Foto de perfil',
                          PhosphorIconsRegular.userCircle,
                          (u) => _fotoPerfil = u,
                          _fotoPerfil,
                        ),
                        _uploadButton(
                          'DNI frente',
                          PhosphorIconsRegular.identificationCard,
                          (u) => _fotoDniFrente = u,
                          _fotoDniFrente,
                        ),
                        _uploadButton(
                          'DNI dorso',
                          PhosphorIconsRegular.identificationCard,
                          (u) => _fotoDniDorso = u,
                          _fotoDniDorso,
                        ),
                        _uploadButton(
                          'Selfie con documento',
                          PhosphorIconsRegular.camera,
                          (u) => _selfieDni = u,
                          _selfieDni,
                        ),
                        const SizedBox(height: 8),
                        _termsCard(),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              _error!,
                              style: GoogleFonts.manrope(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        const SizedBox(height: 20),
                        _submitButton(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Center(
                  child: Text(
                    'DocYa Pro © 2026',
                    style: GoogleFonts.manrope(
                      color: Colors.white54,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _glass({required Widget child}) => ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: Colors.white.withOpacity(0.10)),
            ),
            child: child,
          ),
        ),
      );

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    bool obscure = false,
    bool required = true,
    bool enabled = true,
    String? hintText,
    TextInputType? keyboardType,
    Widget? prefix,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: ctrl,
        obscureText: obscure,
        enabled: enabled,
        keyboardType: keyboardType,
        style: GoogleFonts.manrope(color: Colors.white),
        decoration: _inputStyle(label, icon).copyWith(
          hintText: hintText,
          prefixIcon: prefix,
        ),
        validator: (v) {
          if (!required) return null;
          return v == null || v.isEmpty ? 'Requerido' : null;
        },
      ),
    );
  }

  Widget _uploadButton(
    String label,
    IconData icon,
    void Function(String) cb,
    String? val,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: val != null
              ? ProPalette.secondary
              : Colors.white.withOpacity(0.08),
          minimumSize: const Size(double.infinity, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 0,
        ),
        icon: Icon(icon, color: Colors.white),
        label: Text(
          val != null ? 'OK $label cargado' : 'Subir $label',
          style: GoogleFonts.manrope(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: () => _pickImageAsBase64(cb),
      ),
    );
  }

  Widget _termsCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: _aceptaCondiciones,
            activeColor: ProPalette.secondary,
            side: BorderSide(color: Colors.white.withOpacity(0.24)),
            onChanged: (v) => setState(() => _aceptaCondiciones = v ?? false),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Acepto los terminos y condiciones',
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => TerminosScreen()),
                  ),
                  child: Text(
                    'Ver condiciones',
                    style: GoogleFonts.manrope(
                      color: ProPalette.primary,
                      decoration: TextDecoration.underline,
                      fontWeight: FontWeight.w700,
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

  Widget _submitButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: ProPalette.secondary,
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          elevation: 0,
        ),
        onPressed: _loading ? null : _submit,
        child: _loading
            ? const CircularProgressIndicator(color: Colors.white)
            : Text(
                _isGoogleMode ? 'Guardar perfil profesional' : 'Crear cuenta',
                style: GoogleFonts.manrope(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }

  Widget _appleButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : _submitApple,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Colors.white.withOpacity(0.18)),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF032229),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        icon: const FaIcon(
          FontAwesomeIcons.apple,
          size: 22,
          color: Color(0xFF032229),
        ),
        label: Text(
          'Registrarme con Apple',
          style: GoogleFonts.manrope(
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ),
    );
  }

  Widget _googleButton() {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: _loading ? null : _submitGoogle,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Colors.white.withOpacity(0.18)),
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xFF032229),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        icon: Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
          ),
          child: Text(
            'G',
            style: GoogleFonts.manrope(
              color: const Color(0xFF14B8A6),
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
        ),
        label: Text(
          'Registrarme con Google',
          style: GoogleFonts.manrope(
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ),
    );
  }
}
