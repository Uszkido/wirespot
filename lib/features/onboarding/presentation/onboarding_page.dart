import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/branding/app_branding.dart';
import '../../../core/di/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../settings/domain/entities/app_settings.dart';
import '../../hotspot/presentation/pppoe_radius_guide.dart';

class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    await ref
        .read(settingsRepositoryProvider)
        .writeSetting(AppSettingsKeys.hasCompletedOnboarding, 'true');
    if (!mounted) return;
    context.go(AppRoutes.dashboard);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.wifi_tethering_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppBranding.appName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (_currentPage < 5)
                    TextButton(
                      onPressed: _completeOnboarding,
                      child: const Text('Skip'),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Step ${_currentPage + 1} of 6',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      Text(
                        _currentPage == 5 ? 'Ready to go' : 'Setup guide',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: (_currentPage + 1) / 6,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) => setState(() => _currentPage = index),
                children: [
                  _animatedScene(0, _buildWelcomePage(theme)),
                  _animatedScene(1, _buildRouterSetupPage(theme)),
                  _animatedScene(2, _buildDiscoveryPage(theme)),
                  _animatedScene(3, _buildVpnSetupPage(theme)),
                  _animatedScene(4, _buildCloudBackupPage(theme)),
                  _animatedScene(5, _buildHotspotPage(theme)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                children: [
                  Row(
                    children: List.generate(
                      6,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.only(right: 6),
                        height: 8,
                        width: _currentPage == index ? 24 : 8,
                        decoration: BoxDecoration(
                          color: _currentPage == index
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (_currentPage > 0)
                        OutlinedButton.icon(
                          onPressed: () => _pageController.previousPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut,
                          ),
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('Back'),
                        ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () {
                          if (_currentPage < 5) {
                            _pageController.nextPage(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeInOut,
                            );
                          } else {
                            _completeOnboarding();
                          }
                        },
                        icon: Icon(
                          _currentPage == 5
                              ? Icons.check_circle_outline
                              : Icons.arrow_forward,
                        ),
                        label: Text(_currentPage == 5 ? 'Get Started' : 'Next'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _animatedScene(int index, Widget child) {
    return _AnimatedWalkthroughScene(
      key: ValueKey('walkthrough-scene-$index-$_currentPage'),
      child: child,
    );
  }

  Widget _buildWelcomePage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.wifi_tethering_outlined,
              size: 64,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 32),
          Text(
            'Welcome to ${AppBranding.appName}',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            AppBranding.poweredByLine,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'The complete hotspot management, multi-vendor router control, '
            'and ticketing platform for internet operators.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }

  Widget _buildRouterSetupPage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.router_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 32),
          Text(
            'Multi-Vendor Router Fleet',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Connect and manage MikroTik RouterOS, TP-Link Omada, Ubiquiti UniFi, '
            'Ruijie Cloud, OpenWrt, and Generic routers with unified control.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 32),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.newRouter),
            icon: const Icon(Icons.add),
            label: const Text('Add First Router Now'),
          ),
        ],
      ),
    );
  }

  Widget _buildVpnSetupPage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.vpn_key_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 32),
          Text(
            'Standalone WireGuard VPN',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Use a private tunnel when the router is outside your local network. '
            'WireSpot keeps the configuration on this device and uses it only for router management.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          _buildSetupChecklist(theme),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.wireGuard),
            icon: const Icon(Icons.tune),
            label: const Text('Manage WireGuard Tunnels'),
          ),
        ],
      ),
    );
  }

  Widget _buildDiscoveryPage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_find_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 32),
          Text(
            'Find Your Router Automatically',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'On the Routers screen, tap the Wi-Fi discovery button to find MikroTik routers on your local network. Select a result, verify the details, and save your secure credentials.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          _buildGuideCard(
            theme,
            Icons.verified_user_outlined,
            'Always verify the identity and IP before saving a router.',
          ),
        ],
      ),
    );
  }

  Widget _buildHotspotPage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.wifi_tethering_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 32),
          Text(
            'Run Your Hotspot',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Create vouchers, manage sessions, and configure a hotspot preset directly in WireSpot. After the router API is connected, WinBox and MikroTik are not required for normal hotspot operation. Enable RADIUS in setup to authenticate users through FreeRADIUS or another compatible server.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          _buildGuideCard(
            theme,
            Icons.cloud_done_outlined,
            'Cloud Sync keeps router, voucher, and report data available across devices.',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => showPppoeRadiusGuide(context),
            icon: const Icon(Icons.menu_book_outlined),
            label: const Text('Open PPPoE + FreeRADIUS guide'),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideCard(ThemeData theme, IconData icon, String text) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }

  Widget _buildSetupChecklist(ThemeData theme) {
    const steps = [
      'Import a .conf file, scan a WireGuard QR code, or use a MikroTik Back to Home invitation.',
      'Grant Android VPN permission when prompted.',
      'Connect the tunnel, then add the router using its VPN address.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < steps.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    '${index + 1}',
                    style: theme.textTheme.labelMedium,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(steps[index])),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCloudBackupPage(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.cloud_sync_outlined,
            size: 64,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 32),
          Text(
            'Keep your workspace in sync',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Cloud Sync keeps your router fleet, hotspot users, sessions, '
            'vouchers, reports, and settings available on your other WireSpot devices.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Connect the mobile app to your web workspace',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '1. Create or sign in to your account at the WireSpot web dashboard.\n'
                    '2. Copy the API Base URL, Organization ID, and access code shown in Cloud Sync.\n'
                    '3. Paste them here, save, and tap Test connection.\n'
                    '4. Use Sync Now after adding a router or changing hotspot data.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => context.push(AppRoutes.cloud),
                    icon: const Icon(Icons.cloud_sync_outlined),
                    label: const Text('Configure Cloud Sync'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Gives each onboarding scene a calm, intentional entrance animation. It is
/// entirely local, so the guide remains usable offline and does not depend on
/// a video download or a hosted media player.
class _AnimatedWalkthroughScene extends StatefulWidget {
  const _AnimatedWalkthroughScene({required this.child, super.key});

  final Widget child;

  @override
  State<_AnimatedWalkthroughScene> createState() =>
      _AnimatedWalkthroughSceneState();
}

class _AnimatedWalkthroughSceneState extends State<_AnimatedWalkthroughScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..forward();

  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, .06),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  late final Animation<double> _scale = Tween<double>(
    begin: .97,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(
        position: _slide,
        child: ScaleTransition(scale: _scale, child: widget.child),
      ),
    );
  }
}
