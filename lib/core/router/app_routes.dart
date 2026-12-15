class AppRoutes {
  const AppRoutes._();

  static const splash = '/';
  static const login = '/login';
  static const dashboard = '/dashboard';
  static const routers = '/routers';
  static const newRouter = '/routers/new';
  static const phoneOnlySetup = '/routers/phone-only-setup';
  static const routerTerminal = '/routers/terminal';
  static const hotspot = '/hotspot';
  static const vouchers = '/vouchers';
  static const reports = '/reports';
  static const settings = '/settings';
  static const diagnostics = '/diagnostics';
  static const alerts = '/alerts';
  static const wireGuard = '/wireguard';
  static const permissions = '/permissions';
  static const cloud = '/cloud';
  static const onboarding = '/onboarding';
  static const portalCustomizer = '/hotspot/portal-customizer';
  static const radiusSubscribers = '/hotspot/radius-subscribers';
  static const help = '/help';
  static const about = '/about';

  static String editRouter(String routerId) {
    return '/routers/$routerId/edit';
  }

  static String hotspotTab(String tab) {
    return Uri(path: hotspot, queryParameters: {'tab': tab}).toString();
  }

  static String get hotspotSessions => hotspotTab('sessions');

  static String wireGuardTunnel(String tunnelName) {
    return Uri(
      path: wireGuard,
      queryParameters: {'tunnel': tunnelName},
    ).toString();
  }
}
