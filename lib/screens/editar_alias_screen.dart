import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../globals.dart';
import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';

class EditarAliasScreen extends StatefulWidget {
  final String medicoId;
  final String? aliasActual;

  const EditarAliasScreen({
    super.key,
    required this.medicoId,
    this.aliasActual,
  });

  @override
  State<EditarAliasScreen> createState() => _EditarAliasScreenState();
}

class _EditarAliasScreenState extends State<EditarAliasScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _aliasController;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _aliasController = TextEditingController(text: widget.aliasActual ?? '');
  }

  @override
  void dispose() {
    _aliasController.dispose();
    super.dispose();
  }

  Future<void> _guardarAlias() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token =
          prefs.getString('token') ?? prefs.getString('auth_token_medico');

      final response = await http.patch(
        Uri.parse('$API_URL/auth/medico/${widget.medicoId}/alias'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'alias': _aliasController.text.trim(),
        }),
      );

      if (response.statusCode != 200) {
        throw Exception(response.body);
      }

      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'Guardado',
        message: 'Alias / CBU actualizado correctamente.',
        type: SnackType.success,
      );
      Navigator.pop(context, _aliasController.text.trim());
    } catch (e) {
      if (!mounted) return;
      DocYaSnackbar.show(
        context,
        title: 'Error',
        message: 'No se pudo guardar el alias: $e',
        type: SnackType.error,
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          'Alias / CBU',
          style: GoogleFonts.manrope(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: ProPalette.textMain,
      ),
      body: ProBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              const ProHeroCard(
                icon: PhosphorIconsRegular.wallet,
                eyebrow: 'Cobros',
                title: 'Configura tu alias',
                subtitle:
                    'Usa un alias o CBU valido para que el area administrativa pueda identificar tus pagos.',
              ),
              const SizedBox(height: 18),
              _currentAliasCard(),
              const SizedBox(height: 18),
              ProGlassCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ProEyebrow(text: 'Dato bancario'),
                      const SizedBox(height: 8),
                      Text(
                        'Alias o CBU',
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMain,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Lo guardaremos en tu perfil para futuras liquidaciones.',
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMuted,
                          fontSize: 13.2,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _aliasController,
                        style: GoogleFonts.manrope(color: ProPalette.textMain),
                        cursorColor: ProPalette.accent,
                        decoration: InputDecoration(
                          labelText: 'Alias o CBU',
                          prefixIcon: const Icon(
                            PhosphorIconsRegular.bank,
                            color: ProPalette.primary,
                          ),
                          labelStyle: GoogleFonts.manrope(
                            color: ProPalette.textMuted,
                          ),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.05),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide(
                              color: Colors.white.withOpacity(0.08),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: const BorderSide(
                              color: ProPalette.primary,
                              width: 1.6,
                            ),
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Ingresa un alias o CBU valido';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              ProGlassCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 42,
                      width: 42,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: ProPalette.secondary.withOpacity(0.14),
                      ),
                      child: const Icon(
                        PhosphorIconsRegular.info,
                        color: ProPalette.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Tip: si usas alias, evita espacios y verificalo exactamente igual a tu cuenta bancaria.',
                        style: GoogleFonts.manrope(
                          color: ProPalette.textMuted,
                          fontSize: 13.2,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ProPrimaryButton(
                icon: PhosphorIconsRegular.floppyDisk,
                label: _loading ? 'Guardando...' : 'Guardar alias',
                busy: _loading,
                onTap: _loading ? null : _guardarAlias,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _currentAliasCard() {
    return ProGlassCard(
      child: Row(
        children: [
          Container(
            height: 50,
            width: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.white.withOpacity(0.05),
              border: Border.all(color: Colors.white.withOpacity(0.08)),
            ),
            child: const Icon(
              PhosphorIconsRegular.bank,
              color: ProPalette.accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ProEyebrow(text: 'Actual'),
                const SizedBox(height: 4),
                Text(
                  widget.aliasActual == null ||
                          widget.aliasActual!.trim().isEmpty
                      ? 'Todavia no configuraste un alias'
                      : widget.aliasActual!.trim(),
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMain,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
