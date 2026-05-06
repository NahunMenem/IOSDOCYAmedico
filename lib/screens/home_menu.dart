import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/docya_snackbar.dart';
import '../widgets/pro_ui.dart';
import 'herramientas_screen.dart';
import 'historial_screen.dart';
import 'inicio_screen.dart';
import 'perfil_screen.dart';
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
  String _tipoProfesional = 'medico';

  bool get _esMedico {
    final tipo = _tipoProfesional.toLowerCase().trim();
    return tipo.contains('med') || tipo.contains('doctor') || tipo == 'dr';
  }

  @override
  void initState() {
    super.initState();
    _cargarTipoProfesional();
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
      InicioScreen(userId: widget.userId),
      TeleconsultasPendientesScreen(medicoId: int.parse(widget.userId)),
      HistorialScreen(medicoId: int.parse(widget.userId)),
      HerramientasScreen(medicoId: widget.userId),
      PerfilScreen(
        nombreUsuario: widget.nombreUsuario,
        medicoId: widget.userId,
      ),
    ];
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

    setState(() => _selectedIndex = index);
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
                          label: 'Consultas',
                        ),
                        NavigationDestination(
                          icon: Icon(PhosphorIconsRegular.videoCamera),
                          selectedIcon: Icon(PhosphorIconsFill.videoCamera),
                          label: 'consultas',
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
