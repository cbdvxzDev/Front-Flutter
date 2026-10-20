import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:royal_airlines/core/theme/app_colors.dart';
import 'package:royal_airlines/features/auth/controller/auth_controller.dart';
import 'package:royal_airlines/features/home/screens/home_screen.dart';
import 'package:royal_airlines/features/profile/screens/profile_screen.dart';
import 'package:royal_airlines/features/reservations/repository/reservations_store.dart';
import 'package:royal_airlines/features/traveler_profile/screens/traveler_profile_screen.dart';
import 'package:royal_airlines/shared/widgets/custom_navigation_bar.dart';

/// MainNavigation
/// --------------
/// Contenedor de navegación principal: Inicio, Para ti y Perfil.
/// Usa [IndexedStack] para que cada tab mantenga su estado al cambiar.
///
/// "Mis Reservas" ([ReservationsScreen]) NO vive en este navbar: es un
/// dato 100% personal del usuario (sus propias reservas), así que se
/// accede desde dentro de [ProfileScreen] para no saturar la barra
/// principal con demasiadas opciones.
///
/// También es el ÚNICO punto que sincroniza [ReservationsStore] con la
/// sesión activa: al autenticarse carga el historial desde el backend, y
/// al cerrar sesión limpia el estado en memoria. Vive montado tanto
/// tras el login normal como tras "Explorar sin cuenta" (que remueve el
/// AuthGate del árbol), por eso la sincronización no puede quedar solo
/// en [RoyalAirlinesApp].
class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  bool _initialIndexApplied = false;

  AuthController? _auth;
  String? _syncedUserId;

  static const List<NavItem> _navItems = [
    NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Inicio',
    ),
    NavItem(
      icon: Icons.explore_outlined,
      activeIcon: Icons.explore_rounded,
      label: 'Para ti',
    ),
    NavItem(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Perfil',
    ),
  ];

  static const List<Widget> _tabs = [
    HomeScreen(),
    TravelerProfileScreen(),
    ProfileScreen(),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialIndexApplied) {
      _initialIndexApplied = true;
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is int && args >= 0 && args < _tabs.length) {
        setState(() => _currentIndex = args);
      }
    }

    // Suscripción perezosa al AuthController: funciona tanto si esta
    // pantalla se montó tras un login normal como si el usuario era
    // invitado y acabó de iniciar sesión desde aquí.
    final auth = context.read<AuthController>();
    if (!identical(_auth, auth)) {
      _auth?.removeListener(_syncReservationsWithSession);
      _auth = auth;
      _auth!.addListener(_syncReservationsWithSession);
      _syncReservationsWithSession();
    }
  }

  @override
  void dispose() {
    _auth?.removeListener(_syncReservationsWithSession);
    super.dispose();
  }

  void _syncReservationsWithSession() {
    final store = context.read<ReservationsStore>();
    final user = _auth?.currentUser;

    if (_auth == null || !_auth!.isAuthenticated || user == null) {
      if (_syncedUserId != null) {
        _syncedUserId = null;
        store.clear();
      }
      return;
    }

    if (_syncedUserId == user.id) return;
    _syncedUserId = user.id;
    // Backend primero, disco como fallback (ver ReservationsStore).
    store.loadForUser(user.id);
  }

  void _onTabTapped(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: _currentIndex, children: _tabs),
      bottomNavigationBar: CustomNavigationBar(
        currentIndex: _currentIndex,
        onTap: _onTabTapped,
        items: _navItems,
      ),
    );
  }
}
