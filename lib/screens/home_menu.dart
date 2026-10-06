import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import '../globals.dart';
import '../services/consultation_offer_state.dart';
import 'herramientas_screen.dart';
import 'historial_screen.dart';
import 'inicio_screen.dart';
import 'perfil_screen.dart';
import 'perfil_profesional_screen.dart';
import 'teleconsultas_pendientes_screen.dart';

class HomeMenu extends StatefulWidget {
  final String userId;
  final String nombreUsuario;

  const HomeMenu({
    super.key,
    required this.userId,
    required this.nombreUsuario,
  });

  @override
  State<HomeMenu> createState() => _HomeMenuState();
}

class _HomeMenuState extends State<HomeMenu> {
  int _selectedIndex = 0;
  int _historialRevision = 0;
  bool _consultationMapFocused = false;
  String _tipoProfesional = 'medico';
  bool _modalComoFuncionaMostrado = false;
  bool _perfilProfesionalPromptMostrado = false;
  final PageController _comoFuncionaController = PageController();

  static const List<String> _imagenesComoFuncionaPro = [
    'imagenes-modal/0-pro.png',
    'imagenes-modal/1-pro.png',
    'imagenes-modal/2-pro.png',
    'imagenes-modal/3-pro.png',
    'imagenes-modal/4-pro.png',
    'imagenes-modal/5-pro.png',
    'imagenes-modal/6-pro.png',
    'imagenes-modal/7-pro.png',
    'imagenes-modal/8-pro.png',
  ];

  bool get _esMedico {
    final tipo = _tipoProfesional.toLowerCase().trim();
    return tipo.contains('med') || tipo.contains('doctor') || tipo == 'dr';
  }

  @override
  void initState() {
    super.initState();
    _cargarTipoProfesional();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mostrarPerfilProfesionalSiCorresponde();
    });
  }

  @override
  void dispose() {
    _comoFuncionaController.dispose();
    super.dispose();
  }

  Future<void> _cargarTipoProfesional() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _tipoProfesional = prefs.getString('medico_tipo') ?? 'medico';
    });
  }

  Future<bool> _estaDisponible() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('disponible') ?? false;
  }

  Future<void> _mostrarPerfilProfesionalSiCorresponde() async {
    if (!mounted || _perfilProfesionalPromptMostrado) return;
    _perfilProfesionalPromptMostrado = true;
    final prefs = await SharedPreferences.getInstance();

    try {
      final token = prefs.getString('token') ??
          prefs.getString('auth_token_medico') ??
          '';
      final response = await http.get(
        Uri.parse('$API_URL/auth/medico/${widget.userId}/credenciales'),
        headers: {
          'Content-Type': 'application/json',
          if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );
      if (!mounted || response.statusCode != 200) {
        _mostrarComoFuncionaProSiCorresponde();
        return;
      }
      final profile = jsonDecode(response.body) as Map<String, dynamic>;
      if (profile['migration_pending'] == true) {
        _mostrarComoFuncionaProSiCorresponde();
        return;
      }
      final licenses = profile['matriculas'] as List? ?? const [];
      final specialties = profile['especialidades'] as List? ?? const [];
      final noSpecialty = profile['declara_sin_especialidad'] == true;
      final hasUnspecifiedTraining = specialties.any(
        (item) => item is Map && item['estado_formacion'] == 'no_declarado',
      );
      final needsProfile = licenses.isEmpty ||
          (!noSpecialty && specialties.isEmpty) ||
          hasUnspecifiedTraining;
      if (!needsProfile) {
        _mostrarComoFuncionaProSiCorresponde();
        return;
      }

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            decoration: BoxDecoration(
              color: ProPalette.bgSurface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: ProPalette.accent.withOpacity(0.22)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: ProPalette.accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: const Icon(
                    PhosphorIconsRegular.identificationCard,
                    color: ProPalette.accent,
                    size: 27,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Completá tu perfil profesional',
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMain,
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Revisá tu matrícula, especialidad y formación para mantener tus datos profesionales actualizados. Si no tenés una especialidad para informar, podés declararlo en tu perfil.',
                  style: GoogleFonts.manrope(
                    color: ProPalette.textMuted,
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PerfilProfesionalScreen(
                            medicoId: widget.userId,
                          ),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: ProPalette.accent,
                      foregroundColor: ProPalette.bgBase,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      textStyle: GoogleFonts.manrope(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    child: const Text('Completar ahora'),
                  ),
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: TextButton.styleFrom(
                      foregroundColor: ProPalette.textMuted,
                      minimumSize: const Size.fromHeight(46),
                      textStyle: GoogleFonts.manrope(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    child: const Text('Recordar más tarde'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (_) {
      // Un error al cargar el perfil no debe bloquear el ingreso del médico.
    } finally {
      _mostrarComoFuncionaProSiCorresponde();
    }
  }

  void _bloquearNavegacion() {
    DocYaSnackbar.show(
      context,
      title: 'Modo disponible activo',
      message: 'Ponte en no disponible para navegar por el resto de la app.',
      type: SnackType.warning,
    );
  }

  List<Widget> _screens() {
    return [
      InicioScreen(
        userId: widget.userId,
        onConsultationFocusChanged: (focused) {
          if (mounted &&
              (focused != _consultationMapFocused ||
                  (focused &&
                      consultationOffer.value != null &&
                      _selectedIndex != 0))) {
            setState(() {
              _consultationMapFocused = focused;
              if (focused && consultationOffer.value != null)
                _selectedIndex = 0;
            });
          }
        },
      ),
      TeleconsultasPendientesScreen(medicoId: int.parse(widget.userId)),
      HistorialScreen(
        medicoId: int.parse(widget.userId),
        refreshRevision: _historialRevision,
      ),
      HerramientasScreen(medicoId: widget.userId),
      PerfilScreen(
        nombreUsuario: widget.nombreUsuario,
        medicoId: widget.userId,
        onComoFunciona: _mostrarModalComoFuncionaPro,
      ),
    ];
  }

  Future<void> _mostrarComoFuncionaProSiCorresponde() async {
    if (!mounted ||
        _modalComoFuncionaMostrado ||
        _imagenesComoFuncionaPro.isEmpty) {
      return;
    }

    _modalComoFuncionaMostrado = true;
    final prefs = await SharedPreferences.getInstance();
    final yaVisto = prefs.getBool('docya_pro_como_funciona_v2') ?? false;
    if (yaVisto || !mounted) return;

    await _mostrarModalComoFuncionaPro();
    await prefs.setBool('docya_pro_como_funciona_v2', true);
  }

  Future<void> _mostrarModalComoFuncionaPro() async {
    var paginaActual = 0;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final size = MediaQuery.of(context).size;
            final isLastPage =
                paginaActual == _imagenesComoFuncionaPro.length - 1;

            return Dialog(
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              backgroundColor: Colors.white,
              child: Container(
                height: size.height * 0.92,
                constraints: BoxConstraints(
                  maxWidth: 520,
                  maxHeight: size.height * 0.92,
                ),
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.18),
                      blurRadius: 26,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: ProPalette.primary.withOpacity(0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.help_rounded,
                            color: ProPalette.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Como funciona DocYa Pro?',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.manrope(
                                  color: const Color(0xFF071827),
                                  fontSize: 19,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Guia paso a paso para profesionales.',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.manrope(
                                  color: const Color(0xFF475569),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: PageView.builder(
                          controller: _comoFuncionaController,
                          itemCount: _imagenesComoFuncionaPro.length,
                          onPageChanged: (index) {
                            setDialogState(() => paginaActual = index);
                          },
                          itemBuilder: (context, index) {
                            return ColoredBox(
                              color: Colors.white,
                              child: InteractiveViewer(
                                minScale: 1,
                                maxScale: 4,
                                clipBehavior: Clip.hardEdge,
                                boundaryMargin: EdgeInsets.zero,
                                child: Image.asset(
                                  _imagenesComoFuncionaPro[index],
                                  fit: BoxFit.contain,
                                  width: double.infinity,
                                  height: double.infinity,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _imagenesComoFuncionaPro.length,
                        (index) {
                          final selected = index == paginaActual;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: selected ? 22 : 7,
                            height: 7,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: selected
                                  ? ProPalette.primary
                                  : ProPalette.primary.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: Text(
                              'Omitir todo',
                              style: GoogleFonts.manrope(
                                color: ProPalette.primary,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: ProPalette.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: () {
                              if (isLastPage) {
                                Navigator.of(dialogContext).pop();
                                return;
                              }

                              _comoFuncionaController.nextPage(
                                duration: const Duration(milliseconds: 260),
                                curve: Curves.easeOutCubic,
                              );
                            },
                            child: Text(
                              isLastPage ? 'Empezar' : 'Continuar',
                              style: GoogleFonts.manrope(
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _onItemTapped(int index) async {
    if (index == 3 && !_esMedico) {
      DocYaSnackbar.show(
        context,
        title: 'Acceso medico',
        message: 'El recetario digital esta disponible solo para medicos.',
        type: SnackType.warning,
      );
      return;
    }

    final activo = await _estaDisponible();
    if (activo && index != 0 && index != 1) {
      _bloquearNavegacion();
      return;
    }

    setState(() {
      _selectedIndex = index;
      if (index == 2) _historialRevision++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = _screens();

    return Scaffold(
      extendBody: true,
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
              decoration: BoxDecoration(
                color: ProPalette.bgBase.withOpacity(0.88),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withOpacity(0.10)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.24),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 36,
                    height: 3,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 5),
                  NavigationBarTheme(
                    data: NavigationBarThemeData(
                      backgroundColor: Colors.transparent,
                      indicatorColor: ProPalette.primary.withOpacity(0.16),
                      height: 58,
                      labelTextStyle: WidgetStateProperty.resolveWith((states) {
                        final selected = states.contains(WidgetState.selected);
                        return GoogleFonts.manrope(
                          fontSize: 9.5,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                          color: selected
                              ? ProPalette.primary
                              : ProPalette.textMuted.withOpacity(0.82),
                        );
                      }),
                      iconTheme: WidgetStateProperty.resolveWith((states) {
                        final selected = states.contains(WidgetState.selected);
                        return IconThemeData(
                          color: selected
                              ? ProPalette.primary
                              : ProPalette.textMuted.withOpacity(0.72),
                          size: selected ? 22 : 20,
                        );
                      }),
                    ),
                    child: NavigationBar(
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      selectedIndex: _selectedIndex,
                      onDestinationSelected: _onItemTapped,
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(PhosphorIconsRegular.mapTrifold),
                          selectedIcon: Icon(PhosphorIconsFill.mapTrifold),
                          label: 'Inicio',
                        ),
                        NavigationDestination(
                          icon: Icon(PhosphorIconsRegular.videoCamera),
                          selectedIcon: Icon(PhosphorIconsFill.videoCamera),
                          label: 'Consultas',
                        ),
                        NavigationDestination(
                          icon:
                              Icon(PhosphorIconsRegular.clockCounterClockwise),
                          selectedIcon:
                              Icon(PhosphorIconsFill.clockCounterClockwise),
                          label: 'Historial',
                        ),
                        NavigationDestination(
                          icon: Icon(PhosphorIconsRegular.firstAidKit),
                          selectedIcon: Icon(PhosphorIconsFill.firstAidKit),
                          label: 'Recetario',
                        ),
                        NavigationDestination(
                          icon: Icon(PhosphorIconsRegular.userCircle),
                          selectedIcon: Icon(PhosphorIconsFill.userCircle),
                          label: 'Perfil',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
