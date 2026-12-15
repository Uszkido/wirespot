import '../entities/captive_portal_template.dart';
import '../../../routers/domain/entities/router_entity.dart';
import '../../../routers/domain/services/router_connection_service.dart';

enum CaptivePortalVendor { mikrotik, openwrt, ruijie, generic }

class CaptivePortalService {
  const CaptivePortalService();

  String generateHtml(
    CaptivePortalTemplate template, {
    CaptivePortalVendor vendor = CaptivePortalVendor.mikrotik,
  }) {
    final actionUrl = switch (vendor) {
      CaptivePortalVendor.mikrotik => '\$(link-login-only)',
      CaptivePortalVendor.openwrt => '\$authtarget',
      CaptivePortalVendor.ruijie => '\$(link-login)',
      CaptivePortalVendor.generic => '/login',
    };

    final usernameField = switch (vendor) {
      CaptivePortalVendor.mikrotik => 'username',
      CaptivePortalVendor.openwrt => 'tok',
      CaptivePortalVendor.ruijie => 'username',
      CaptivePortalVendor.generic => 'username',
    };

    final logo = template.logoUrl.trim().isEmpty
        ? ''
        : '<img class="logo" src="${template.logoUrl}" alt="${template.businessName} logo">';
    return '''<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${template.businessName} - Hotspot Login</title>
  <style>
    :root {
      --primary: ${template.primaryColorHex};
      --bg: ${template.backgroundColorHex};
      --card: ${template.cardColorHex};
      --text: ${template.textColorHex};
    }
    * { margin: 0; padding: 0; box-sizing: border-box; font-family: 'Inter', system-ui, sans-serif; }
    body {
      background: var(--bg);
      color: var(--text);
      display: flex;
      justify-content: center;
      align-items: center;
      min-height: 100vh;
      padding: 16px;
    }
    .card {
      background: var(--card);
      border: 1px solid rgba(255, 255, 255, 0.1);
      border-radius: 16px;
      padding: 32px 24px;
      width: 100%;
      max-width: 420px;
      box-shadow: 0 20px 40px rgba(0, 0, 0, 0.4);
      text-align: center;
    }
    .badge {
      display: inline-block;
      padding: 6px 12px;
      background: rgba(255, 255, 255, 0.08);
      border-radius: 20px;
      font-size: 12px;
      font-weight: 600;
      color: var(--primary);
      margin-bottom: 16px;
    }
    .logo { display:block; max-width:120px; max-height:64px; margin:0 auto 16px; object-fit:contain; border-radius:10px; }
    h1 { font-size: 22px; font-weight: 700; margin-bottom: 8px; }
    p.tagline { font-size: 14px; opacity: 0.8; margin-bottom: 24px; }
    .form-group { margin-bottom: 16px; text-align: left; }
    label { font-size: 12px; font-weight: 600; opacity: 0.9; display: block; margin-bottom: 6px; }
    input {
      width: 100%;
      padding: 12px 14px;
      border-radius: 8px;
      border: 1px solid rgba(255, 255, 255, 0.2);
      background: rgba(0, 0, 0, 0.2);
      color: var(--text);
      font-size: 14px;
      outline: none;
    }
    input:focus { border-color: var(--primary); }
    button {
      width: 100%;
      padding: 14px;
      border-radius: 8px;
      border: none;
      background: var(--primary);
      color: #ffffff;
      font-size: 15px;
      font-weight: 700;
      cursor: pointer;
      margin-top: 12px;
    }
    .footer { font-size: 11px; opacity: 0.6; margin-top: 24px; line-height: 1.4; }
  </style>
</head>
<body>
  <div class="card">
    $logo
    <div class="badge">${template.businessName}</div>
    <h1>${template.welcomeHeadline}</h1>
    <p class="tagline">${template.tagline}</p>

    <form action="$actionUrl" method="post">
      ${template.showVoucherInput && !template.showMemberInput ? '''
      <div class="form-group">
        <label for="voucher">Voucher Code</label>
        <input type="text" id="voucher" name="$usernameField" placeholder="Enter voucher code (e.g. WS-8A2F)" required>
      </div>
      ''' : ''}
      ${template.showMemberInput ? '''
      <div class="form-group">
        <label for="username">${template.showVoucherInput ? 'Username or voucher code' : 'Username'}</label>
        <input type="text" id="username" name="$usernameField" placeholder="${template.showVoucherInput ? 'Username or voucher code' : 'Username'}" autocomplete="username" required>
      </div>
      <div class="form-group">
        <label for="password">Password</label>
        <input type="password" id="password" name="password" placeholder="Password" autocomplete="current-password" required>
      </div>
      ''' : ''}
      <button type="submit">${template.loginButtonLabel}</button>
    </form>

    <div class="footer">
      <p>${template.termsAndConditions}</p>
      <p style="margin-top: 6px;">${template.supportContact}</p>
      <p style="margin-top: 6px; font-size: 10px;">Powered by WireSpot</p>
    </div>
  </div>
</body>
</html>''';
  }

  /// Uploads the generated login page through the already-authenticated
  /// RouterOS API connection. RouterOS stores hotspot files under `hotspot/`.
  /// The caller must have selected the router and validated its credentials.
  Future<void> deployToRouter({
    required RouterEntity router,
    required RouterConnectionService connection,
    required CaptivePortalTemplate template,
    required CaptivePortalVendor vendor,
  }) async {
    if (vendor != CaptivePortalVendor.mikrotik) {
      throw UnsupportedError(
        'Direct portal upload is currently supported for MikroTik RouterOS.',
      );
    }
    final html = generateHtml(template, vendor: vendor);
    if (html.length > 512 * 1024) {
      throw StateError(
        'Portal package is larger than the safe RouterOS upload limit.',
      );
    }
    await connection.execute(
      router,
      '/system/backup/save',
      attributes: {'name': 'wirespot-portal-backup'},
    );
    final files = await connection.execute(
      router,
      '/file/print',
      queries: ['=name=hotspot/login.html'],
    );
    final fileId = files.records.isEmpty ? null : files.records.first['.id'];
    if (fileId == null || fileId.isEmpty) {
      await connection.execute(
        router,
        '/file/add',
        attributes: {'name': 'hotspot/login.html', 'contents': html},
      );
    } else {
      await connection.execute(
        router,
        '/file/set',
        attributes: {'.id': fileId, 'contents': html},
      );
    }
    final profiles = await connection.execute(
      router,
      '/ip/hotspot/profile/print',
      queries: ['=name=wirespot-profile'],
    );
    final profileId = profiles.records.isEmpty
        ? null
        : profiles.records.first['.id'];
    if (profileId != null && profileId.isNotEmpty) {
      await connection.execute(
        router,
        '/ip/hotspot/profile/set',
        attributes: {'.id': profileId, 'html-directory': 'hotspot'},
      );
    }
  }
}
