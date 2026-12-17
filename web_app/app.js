// ═══════════════════════════════════════════════════════════════
// WireSpot Cloud Web Application Logic v2.0
// ═══════════════════════════════════════════════════════════════

document.addEventListener('DOMContentLoaded', () => {
  // Use the local API during development and the hosted API from Firebase.
  // This lets first-time Firebase users sign up without entering localhost.
  const defaultApiBaseUrl = ['127.0.0.1', 'localhost'].includes(window.location.hostname)
    ? 'http://127.0.0.1:8080'
    : 'https://wirespot-api.onrender.com';

  // ─── Initial State ───
  const defaultState = {
    activeTab: 'tab-dashboard',
    // A new workspace contains no fabricated routers, users, telemetry, or
    // billing records. These collections are populated only by local actions
    // or a successful cloud sync.
    routers: [],
    hotspotUsers: [],
    userProfiles: [],
    sessions: [],
    vouchers: [],
    sales: [],
    telemetry: [],
    printers: [],
    routerGroups: [],
    wireGuardConfigs: [],
    cloudQueue: [],
    events: []
  };

  // Load state from localStorage or use defaults
  const savedState = localStorage.getItem('wirespot_web_state');
  // Start with an honest empty workspace instead of presenting sample records
  // as if they were connected customer data. Records appear after pairing or
  // after the operator creates them in this browser.
  const emptyWorkspace = {
    ...defaultState,
    routers: [],
    hotspotUsers: [],
    userProfiles: [],
    sessions: [],
    vouchers: [],
    sales: [],
    printers: [],
    routerGroups: [],
    wireGuardConfigs: [],
    cloudQueue: [],
    events: []
  };
  const state = savedState ? JSON.parse(savedState) : emptyWorkspace;

  // Clear the records shipped by the earlier demo build, but preserve any
  // records an operator has created locally.
  const hasDemoRecords = state.routers?.some(r => r.name === 'Main-Gateway-MikroTik') &&
    state.vouchers?.some(v => v.code === 'WS-8A2F');
  if (hasDemoRecords) {
    Object.assign(state, emptyWorkspace);
    localStorage.removeItem('wirespot_web_state');
  }

  const saveState = () => {
    localStorage.setItem('wirespot_web_state', JSON.stringify(state));
  };

  // Normalize the mobile BackupPayload into the dashboard's view model. The
  // mobile app is the source of truth for router/profile/settings data; the
  // dashboard should display those records instead of keeping a second demo
  // schema that silently drops them.
  const applyCloudBackup = backup => {
    if (!backup || typeof backup !== 'object') return false;
    if (Array.isArray(backup.routers)) {
      state.routers = backup.routers.map(router => ({
        ...router,
        ip: router.ip || router.host || '',
        port: Number(router.port || router.apiPort || 8728),
        status: router.status || (router.isEnabled === false ? 'disabled' : 'configured'),
        users: Number(router.users || 0),
      }));
    }
    if (Array.isArray(backup.vouchers)) {
      state.vouchers = backup.vouchers.map(voucher => ({
        ...voucher,
        code: voucher.code || voucher.username || voucher.id || ''
      }));
    }
    if (Array.isArray(backup.hotspotUsers)) {
      state.hotspotUsers = backup.hotspotUsers.map(user => ({
        ...user,
        username: user.username || user.name || user.id || '',
        profile: user.profile || 'default'
      }));
    }
    if (Array.isArray(backup.userProfiles)) state.userProfiles = backup.userProfiles;
    if (Array.isArray(backup.sessions)) state.sessions = backup.sessions;
    if (Array.isArray(backup.sales)) {
      state.sales = backup.sales.map(sale => ({
        ...sale,
        amount: Number.isFinite(Number(sale.amount))
          ? Number(sale.amount)
          : (Number(sale.amountMinor) || 0) / 100,
        soldAt: sale.soldAt || sale.createdAt || new Date().toISOString(),
      }));
    }
    if (Array.isArray(backup.telemetry)) state.telemetry = backup.telemetry;
    if (Array.isArray(backup.printers)) state.printers = backup.printers;
    if (Array.isArray(backup.routerGroups)) state.routerGroups = backup.routerGroups;
    if (Array.isArray(backup.wireGuardConfigs)) state.wireGuardConfigs = backup.wireGuardConfigs;
    if (Array.isArray(backup.hotspotProfiles)) {
      state.userProfiles = backup.hotspotProfiles.map(profile => ({
        ...profile,
        downSpeed: profile.downSpeed || profile.rateLimit || '—',
        upSpeed: profile.upSpeed || profile.rateLimit || '—',
        timeout: profile.timeout || (profile.validityMinutes ? `${profile.validityMinutes}m` : 'Unlimited'),
        sharedUsers: Number(profile.sharedUsers || 1),
      }));
    }
    if (backup.settings && typeof backup.settings === 'object') {
      if (backup.settings.currencyCode) localStorage.setItem('wirespot_currency', backup.settings.currencyCode);
      state.businessSettings = backup.settings;
    }
    return true;
  };

  const recordKey = record => {
    if (!record || typeof record !== 'object') return `anonymous-${Math.random()}`;
    return String(record.syncKey || record.id || record.name || record.code || record.host || JSON.stringify(record));
  };

  // Keep local-only records, while applying the cloud version when both
  // devices contain the same record. This mirrors the mobile companion merge
  // policy and prevents the web dashboard from replacing the shared backup
  // with its smaller browser-only schema.
  const mergeRecords = (local, remote) => {
    const merged = new Map();
    (Array.isArray(local) ? local : []).forEach(record => merged.set(recordKey(record), record));
    (Array.isArray(remote) ? remote : []).forEach(record => merged.set(recordKey(record), record));
    return [...merged.values()];
  };

  const buildWebBackup = () => ({
    version: 1,
    exportedAt: new Date().toISOString(),
    settings: state.businessSettings || {},
    routers: state.routers,
    hotspotUsers: state.hotspotUsers,
    userProfiles: state.userProfiles,
    sessions: state.sessions,
    vouchers: state.vouchers,
    sales: state.sales,
    telemetry: state.telemetry,
    printers: state.printers,
    routerGroups: state.routerGroups,
    wireGuardConfigs: state.wireGuardConfigs
  });

  const mergeCloudBackups = (local, remote) => {
    const localBackup = local || buildWebBackup();
    const remoteBackup = remote || {};
    return {
      version: Math.max(Number(localBackup.version) || 1, Number(remoteBackup.version) || 1),
      exportedAt: new Date().toISOString(),
      settings: { ...(localBackup.settings || {}), ...(remoteBackup.settings || {}) },
      routers: mergeRecords(localBackup.routers, remoteBackup.routers),
      hotspotUsers: mergeRecords(localBackup.hotspotUsers, remoteBackup.hotspotUsers),
      userProfiles: mergeRecords(localBackup.userProfiles, remoteBackup.userProfiles),
      sessions: mergeRecords(localBackup.sessions, remoteBackup.sessions),
      vouchers: mergeRecords(localBackup.vouchers, remoteBackup.vouchers),
      sales: mergeRecords(localBackup.sales, remoteBackup.sales),
      telemetry: mergeRecords(localBackup.telemetry, remoteBackup.telemetry),
      printers: mergeRecords(localBackup.printers, remoteBackup.printers),
      hotspotProfiles: mergeRecords(localBackup.hotspotProfiles, remoteBackup.hotspotProfiles),
      routerGroups: mergeRecords(localBackup.routerGroups, remoteBackup.routerGroups),
      wireGuardConfigs: mergeRecords(localBackup.wireGuardConfigs, remoteBackup.wireGuardConfigs)
    };
  };

  // Inventory and telemetry arrive through separate sync streams. Reconcile
  // cards from the latest observed frame so a fresh mobile report can correct
  // a stale inventory status without fabricating data.
  const reconcileRoutersFromTelemetry = () => {
    if (!Array.isArray(state.routers) || !Array.isArray(state.telemetry)) return;
    const latestByRouter = new Map();
    state.telemetry.forEach(frame => {
      const key = String(frame?.routerId || frame?.id || '').trim().toLowerCase();
      if (!key) return;
      const incomingAt = new Date(frame.timestamp || frame.recordedAt || 0).getTime();
      const current = latestByRouter.get(key);
      const currentAt = current ? new Date(current.timestamp || current.recordedAt || 0).getTime() : -1;
      if (!current || incomingAt >= currentAt) latestByRouter.set(key, frame);
    });
    const now = Date.now();
    state.routers = state.routers.map(router => {
      const keys = [router.id, router.routerId, router.ip, router.host]
        .map(value => String(value || '').trim().toLowerCase())
        .filter(Boolean);
      const frame = keys.map(key => latestByRouter.get(key)).find(Boolean);
      if (!frame) return router;
      const reportedAt = new Date(frame.timestamp || frame.recordedAt || 0).getTime();
      const fresh = Number.isFinite(reportedAt) && reportedAt > 0 && now - reportedAt <= 90_000;
      return {
        ...router,
        ...(Number.isFinite(Number(frame.cpuLoad)) ? { cpuLoad: Number(frame.cpuLoad) } : {}),
        ...(Number.isFinite(Number(frame.freeMemoryMb)) ? { freeMemoryMb: Number(frame.freeMemoryMb) } : {}),
        ...(Number.isFinite(Number(frame.totalMemoryMb)) ? { totalMemoryMb: Number(frame.totalMemoryMb) } : {}),
        ...(Number.isFinite(Number(frame.activeHotspotUsersCount))
          ? { users: Number(frame.activeHotspotUsersCount) }
          : {}),
        ...(frame.timestamp || frame.recordedAt ? { telemetryAt: frame.timestamp || frame.recordedAt } : {}),
        // Do not keep reporting a router as online forever after its last
        // frame expires. A stale frame is still useful for diagnostics, but
        // it must not be presented as live telemetry.
        ...(fresh
          ? { status: 'online' }
          : router.status === 'online'
            ? { status: 'stale' }
            : {}),
      };
    });
  };

  const currentCurrency = () => localStorage.getItem('wirespot_currency') || 'NGN';
  const formatMoney = amount => {
    const currency = currentCurrency();
    return new Intl.NumberFormat(undefined, { style: 'currency', currency, maximumFractionDigits: 2 }).format(Number(amount) || 0);
  };

  // Revenue is based on completed sales/transactions, never on vouchers merely
  // generated for stock. Older backups have no sales collection, so only
  // vouchers explicitly marked sold are used as a backwards-compatible fallback.
  const salesRecords = () => {
    if (Array.isArray(state.sales) && state.sales.length) return state.sales;
    return (Array.isArray(state.vouchers) ? state.vouchers : [])
      .filter(v => v.soldAt || ['sold', 'paid', 'completed'].includes(String(v.status || '').toLowerCase()))
      .map(v => ({
        id: `voucher-sale:${v.id || v.code}`,
        voucherId: v.id || v.code,
        routerId: v.routerId || '',
        amount: Number(v.price) || (Number(v.priceMinor) || 0) / 100,
        currency: v.currency || currentCurrency(),
        soldAt: v.soldAt || v.createdAt,
        paymentMethod: v.paymentMethod || 'Voucher sale',
      }));
  };

  const saleAmount = sale => Number.isFinite(Number(sale?.amount))
    ? Number(sale.amount)
    : (Number(sale?.amountMinor) || 0) / 100;
  const saleDate = sale => new Date(String(sale?.soldAt || sale?.createdAt || '').replace(' ', 'T'));

  const emptyRow = (columns, message) =>
    `<tr><td colspan="${columns}" class="empty-state"><i class="fa-regular fa-folder-open"></i><span>${message}</span></td></tr>`;

  // ─── Toast System ───
  const showToast = (message, type = 'success') => {
    const container = document.getElementById('toast-container');
    const toast = document.createElement('div');
    toast.className = `toast ${type}`;

    const icons = {
      success: '<i class="fa-solid fa-circle-check"></i>',
      error: '<i class="fa-solid fa-circle-exclamation"></i>',
      info: '<i class="fa-solid fa-circle-info"></i>',
      warning: '<i class="fa-solid fa-triangle-exclamation"></i>'
    };

    toast.innerHTML = `
      ${icons[type] || icons.info}
      <span>${message}</span>
      <div class="toast-progress"></div>
    `;

    container.appendChild(toast);

    // Trigger animation
    requestAnimationFrame(() => toast.classList.add('show'));

    setTimeout(() => {
      toast.classList.remove('show');
      setTimeout(() => toast.remove(), 400);
    }, 3000);
  };

  // ─── Navigation Logic ───
  const activateTab = item => {
      const targetTab = item.getAttribute('data-tab');
      const targetElement = document.getElementById(targetTab);
      if (!targetElement) {
        showToast('This workspace section is unavailable in the current build.', 'error');
        return;
      }
      if (targetTab === 'tab-reports' && !guardWebPermission('financialReports')) return;

      // Validate the destination before clearing the current tab. A denied or
      // stale destination must never leave the dashboard with a blank page.
      document.querySelectorAll('.nav-item').forEach(i => i.classList.remove('active'));
      document.querySelectorAll('.tab-content').forEach(t => t.classList.remove('active'));
      item.classList.add('active');
      targetElement.classList.add('active');

      const titleMap = {
        'tab-dashboard': 'Dashboard',
        'tab-routers': 'Router Fleet Inventory',
        'tab-users-advanced': 'Hotspot Users & Profiles',
        'tab-sessions': 'Live Hotspot Sessions',
        'tab-vouchers': 'Voucher Batch & Inventory',
        'tab-subscriptions': 'Subscriptions & Billing',
        'tab-cloud': 'WireSpot Cloud Sync Center',
        'tab-reports': 'Sales Analytics & Export',
        'tab-help': 'Help & FAQ',
        'tab-about': 'About WireSpot'
      };
      document.getElementById('page-title').textContent = titleMap[targetTab] || 'Dashboard';
      history.replaceState(null, '', `#${targetTab.replace(/^tab-/, '')}`);
      document.querySelector('.sidebar')?.classList.remove('mobile-open');
      document.getElementById('btn-mobile-menu')?.setAttribute('aria-expanded', 'false');
  };
  document.querySelectorAll('.nav-item').forEach(item => {
    item.setAttribute('role', 'button');
    item.setAttribute('tabindex', '0');
    item.addEventListener('click', () => activateTab(item));
    item.addEventListener('keydown', event => {
      if (event.key === 'Enter' || event.key === ' ') {
        event.preventDefault();
        activateTab(item);
      }
    });
  });

  const initialTab = location.hash ? document.querySelector(`[data-tab="tab-${location.hash.slice(1)}"]`) : null;
  if (initialTab) activateTab(initialTab);
  else document.querySelector('[data-tab="tab-dashboard"]')?.click();

  const mobileMenuButton = document.getElementById('btn-mobile-menu');
  mobileMenuButton?.addEventListener('click', () => {
    const sidebar = document.querySelector('.sidebar');
    const isOpen = sidebar?.classList.toggle('mobile-open') ?? false;
    mobileMenuButton.setAttribute('aria-expanded', String(isOpen));
  });

  // ─── Render Functions ───
  const renderEvents = () => {
    const tbody = document.getElementById('events-table-body');
    if (!tbody) return;
    tbody.innerHTML = state.events.length ? state.events.map(ev => `
      <tr>
        <td><code>${ev.time}</code></td>
        <td><strong>${ev.source}</strong></td>
        <td>${ev.desc}</td>
        <td><span class="badge badge-${ev.status === 'success' ? 'success' : 'info'}">${ev.status}</span></td>
      </tr>
    `).join('') : emptyRow(4, 'No events yet. Connect a router to begin monitoring.');
  };

  const renderWorkspaceOperations = () => {
    const set = (id, value) => { const element = document.getElementById(id); if (element) element.textContent = String(value); };
    set('ops-users', state.hotspotUsers.length);
    set('ops-sessions', state.sessions.length);
    set('ops-profiles', state.userProfiles.length);
    set('ops-queue', state.cloudQueue.filter(item => item.status === 'pending').length);
    set('ops-bindings', state.wireGuardConfigs.length);
    // This renderer runs during the initial page paint, before the cloud
    // controls and their readCloudConfig helper are initialized. Read the
    // persisted values directly here so one early summary cannot abort the
    // rest of dashboard setup (including authentication handlers).
    let cloud = {};
    try {
      cloud = JSON.parse(localStorage.getItem('wirespot_web_cloud_config') || '{}');
    } catch (_) {
      cloud = {};
    }
    set('ops-deployment', cloud.url && cloud.token ? 'Connected' : 'Offline');
  };
  document.querySelectorAll('[data-operation-tab]').forEach(button => button.addEventListener('click', () => {
    document.querySelector(`[data-tab="${button.dataset.operationTab}"]`)?.click();
  }));

  let routerSearch = '';
  let routerVendor = 'all';

  const renderRouters = () => {
    const tbody = document.getElementById('routers-table-body');
    if (!tbody) return;
    const filtered = state.routers.filter(router => {
      const matchesText = `${router.name} ${router.vendor} ${router.ip}`.toLowerCase().includes(routerSearch);
      const matchesVendor = routerVendor === 'all' || router.vendor.toLowerCase().includes(routerVendor.toLowerCase());
      return matchesText && matchesVendor;
    });
    tbody.innerHTML = filtered.length ? filtered.map(r => `
      <tr>
        <td><strong>${r.name}</strong></td>
        <td>${r.vendor}</td>
        <td><code>${r.ip}</code></td>
        <td>${r.port}</td>
        <td><span class="badge badge-${r.status === 'online' ? 'success' : r.status === 'restarting' ? 'warning' : 'info'}"><i class="fa-solid fa-${r.status === 'online' ? 'check' : r.status === 'restarting' ? 'rotate' : 'circle-info'}"></i> ${r.status}</span></td>
        <td>${r.users} Users</td>
        <td><div class="router-actions">
          <button class="btn btn-primary btn-open-cli" data-router="${r.name}"><i class="fa-solid fa-terminal"></i> CLI</button>
          <button class="btn btn-secondary btn-edit-router" data-router="${r.name}"><i class="fa-solid fa-pen"></i> Edit</button>
          <button class="btn btn-secondary btn-reboot" data-router="${r.name}"><i class="fa-solid fa-power-off"></i> Reboot</button>
          <button class="btn btn-danger btn-delete-router" data-router="${r.name}"><i class="fa-solid fa-trash"></i> Remove</button>
        </div>
        </td>
      </tr>
    `).join('') : emptyRow(7, state.routers.length ? 'No routers match these filters.' : 'No routers connected. Use Add Router or pair a device.');

    document.querySelectorAll('.btn-open-cli').forEach(b => {
      b.addEventListener('click', () => {
        const rName = b.getAttribute('data-router');
        document.getElementById('cli-router-name').textContent = `Connected to ${rName}`;
        document.getElementById('modal-cli').classList.add('active');
      });
    });

    document.querySelectorAll('.btn-reboot').forEach(b => {
      b.addEventListener('click', async () => {
        if (!guardWebPermission('routerManagement')) return;
        const rName = b.getAttribute('data-router');
        const router = state.routers.find(item => item.name === rName);
        if (!router) return;
        try {
          const result = await cloudRequest('api/v1/commands/pending', {
            method: 'POST',
            body: JSON.stringify({ targetResourceId: router.id || router.ip, type: 'remote_reboot', params: { host: router.ip, port: router.port } })
          });
          state.events.unshift({ time: new Date().toTimeString().substring(0, 8), source: 'CommandQueue', desc: `Reboot queued for ${rName} (${result.id})`, status: 'info' });
          saveState(); renderEvents();
          showToast(`Reboot queued for ${rName}; it will run when the mobile agent is online.`, 'info');
        } catch (error) {
          showToast(`Reboot was not sent: ${error.message}`, 'error');
        }
      });
    });

    document.querySelectorAll('.btn-edit-router').forEach(b => {
      b.addEventListener('click', async () => {
        if (!guardWebPermission('routerManagement')) return;
        const router = state.routers.find(item => item.name === b.getAttribute('data-router'));
        if (!router) return;
        const name = prompt('Router name:', router.name)?.trim();
        if (!name) return;
        const ip = prompt('Management address:', router.ip)?.trim();
        if (!ip) return;
        const port = Number(prompt('Management port:', router.port));
        if (!Number.isInteger(port) || port < 1 || port > 65535) {
          showToast('Enter a valid port between 1 and 65535.', 'error');
          return;
        }
        const duplicate = state.routers.some(item => item !== router && item.name.toLowerCase() === name.toLowerCase());
        if (duplicate) {
          showToast('A router with that name already exists.', 'error');
          return;
        }
        router.name = name;
        router.ip = ip;
        router.port = port;
        saveState();
        renderRouters();
        renderSummary();
        try {
          await syncRouterInventory();
          showToast(`${name} updated and synchronized.`, 'success');
        } catch (error) {
          showToast(`${name} updated locally; cloud sync failed: ${error.message}`, 'warning');
        }
      });
    });

    document.querySelectorAll('.btn-delete-router').forEach(b => {
      b.addEventListener('click', async () => {
        if (!guardWebPermission('routerManagement')) return;
        const name = b.getAttribute('data-router');
        const index = state.routers.findIndex(item => item.name === name);
        if (index < 0 || !confirm(`Remove ${name} from this workspace?`)) return;
        state.routers.splice(index, 1);
        saveState();
        renderRouters();
        renderSummary();
        renderSetupGuide();
        try {
          await syncRouterInventory();
          showToast(`${name} removed and synchronized.`, 'info');
        } catch (error) {
          showToast(`${name} removed locally; cloud sync failed: ${error.message}`, 'warning');
        }
      });
    });
  };

  let hotspotUserSearch = '';
  const renderHotspotUsers = () => {
    const tbody = document.getElementById('hotspot-users-table-body');
    if (!tbody) return;
    const users = state.hotspotUsers.filter(user => `${user.username} ${user.profile}`.toLowerCase().includes(hotspotUserSearch));
    tbody.innerHTML = users.length ? users.map((u) => {
      const idx = state.hotspotUsers.indexOf(u);
      return `
      <tr>
        <td><strong>${u.username}</strong>${u.syncStatus === 'queued' ? ' <span class="badge badge-warning">Queued</span>' : ''}</td>
        <td><span class="badge badge-info">${u.profile}</span></td>
        <td>${u.uptimeLimit}</td>
        <td>${u.dataLimit}</td>
        <td><button class="btn btn-secondary btn-reset-user" data-user="${u.username}" style="padding: 4px 10px; font-size: 11px;"><i class="fa-solid fa-rotate-left"></i> Reset</button></td>
        <td>
          <button class="btn btn-danger btn-del-user" data-idx="${idx}" style="padding: 4px 10px; font-size: 11px;"><i class="fa-solid fa-trash"></i> Delete</button>
        </td>
      </tr>
    `;
    }).join('') : emptyRow(6, state.hotspotUsers.length ? 'No users match your search.' : 'No hotspot users yet.');

    document.querySelectorAll('.btn-reset-user').forEach(b => {
      b.addEventListener('click', () => {
        if (!guardWebPermission('routerManagement')) return;
        const username = b.getAttribute('data-user');
        const user = state.hotspotUsers.find(item => item.username === username);
        if (!user) return;
        user.bytesIn = '0 B'; user.bytesOut = '0 B';
        saveState(); renderHotspotUsers();
        showToast(`Counters reset for ${username}.`, 'success');
      });
    });

    document.querySelectorAll('.btn-del-user').forEach(b => {
      b.addEventListener('click', () => {
        if (!guardWebPermission('routerManagement')) return;
        const idx = b.getAttribute('data-idx');
        const removed = state.hotspotUsers.splice(idx, 1);
        saveState();
        renderHotspotUsers();
        showToast(`Deleted user ${removed[0].username}`, 'info');
      });
    });
  };

  const renderUserProfiles = () => {
    const tbody = document.getElementById('user-profiles-table-body');
    if (!tbody) return;
    tbody.innerHTML = state.userProfiles.length ? state.userProfiles.map(p => `
      <tr>
        <td><strong>${p.name}</strong>${p.syncStatus === 'queued' ? ' <span class="badge badge-warning">Queued</span>' : ''}</td>
        <td>${p.downSpeed}</td>
        <td>${p.upSpeed}</td>
        <td>${p.sharedUsers} User(s)</td>
        <td>${p.timeout}</td>
        <td>
          <button class="btn btn-secondary btn-edit-profile" data-profile="${p.name}" style="padding: 4px 10px; font-size: 11px; margin-right: 4px;"><i class="fa-solid fa-pen"></i> Edit</button>
          <button class="btn btn-danger btn-delete-profile" data-profile="${p.name}" style="padding: 4px 10px; font-size: 11px;"><i class="fa-solid fa-trash"></i> Delete</button>
        </td>
      </tr>
    `).join('') : emptyRow(6, 'No profiles configured yet.');

    document.querySelectorAll('.btn-edit-profile').forEach(b => {
      b.addEventListener('click', () => {
        if (!guardWebPermission('routerManagement')) return;
        const profile = state.userProfiles.find(item => item.name === b.getAttribute('data-profile'));
        if (!profile) return;
        const speed = prompt('Download speed:', profile.downSpeed);
        if (!speed) return;
        const timeout = prompt('Session timeout:', profile.timeout);
        if (!timeout) return;
        profile.downSpeed = speed.trim(); profile.timeout = timeout.trim();
        saveState(); renderUserProfiles();
        showToast(`Profile ${profile.name} updated.`, 'success');
      });
    });

    document.querySelectorAll('.btn-delete-profile').forEach(b => {
      b.addEventListener('click', () => {
        if (!guardWebPermission('routerManagement')) return;
        const name = b.getAttribute('data-profile');
        const inUse = state.hotspotUsers.some(user => user.profile === name);
        if (inUse) {
          showToast(`Cannot delete ${name} while hotspot users still use it.`, 'error');
          return;
        }
        if (!confirm(`Delete profile ${name}?`)) return;
        state.userProfiles = state.userProfiles.filter(profile => profile.name !== name);
        saveState();
        renderUserProfiles();
        showToast(`Profile ${name} deleted.`, 'info');
      });
    });
  };

  const renderSessions = () => {
    const tbody = document.getElementById('sessions-table-body');
    if (!tbody) return;
    tbody.innerHTML = state.sessions.length ? state.sessions.map((s, idx) => `
      <tr>
        <td><strong>${s.username}</strong></td>
        <td><code>${s.mac}</code></td>
        <td>${s.ip}</td>
        <td>${s.uptime}</td>
        <td>${s.bytesIn}</td>
        <td>${s.bytesOut}</td>
        <td>
          <button class="btn btn-danger btn-kick" data-idx="${idx}" style="padding: 4px 10px; font-size: 11px;"><i class="fa-solid fa-user-xmark"></i> Disconnect</button>
        </td>
      </tr>
    `).join('') : emptyRow(7, 'No live sessions.');

    document.querySelectorAll('.btn-kick').forEach(b => {
      b.addEventListener('click', () => {
        if (!guardWebPermission('disconnectSessions')) return;
        const idx = b.getAttribute('data-idx');
        const user = state.sessions[idx].username;
        state.sessions.splice(idx, 1);
        saveState();
        renderSessions();
        showToast(`Disconnected hotspot user ${user}`, 'info');
      });
    });
  };

  const renderVouchers = (filter = '') => {
    const tbody = document.getElementById('vouchers-table-body');
    if (!tbody) return;
    const total = state.vouchers.length;
    const unused = state.vouchers.filter(v => String(v.status || '').toLowerCase() === 'unused').length;
    const active = state.vouchers.filter(v => String(v.status || '').toLowerCase() === 'active').length;
    const expired = state.vouchers.filter(v => String(v.status || '').toLowerCase() === 'expired').length;
    const setCount = (id, value) => {
      const element = document.getElementById(id);
      if (element) element.textContent = String(value);
    };
    setCount('total-vouchers-count', total);
    setCount('unused-vouchers-count', unused);
    setCount('active-vouchers-count', active);
    setCount('expired-vouchers-count', expired);
    const filtered = state.vouchers.filter(v => v.code.toLowerCase().includes(filter.toLowerCase()));
    tbody.innerHTML = filtered.length ? filtered.map(v => `
      <tr>
        <td><strong style="font-family: monospace; font-size: 14px; color: var(--accent);">${v.code}</strong></td>
        <td>${v.profile}</td>
        <td>${formatMoney(v.price)}</td>
        <td>${v.createdAt}</td>
        <td>
          <span class="badge badge-${v.status === 'unused' ? 'success' : v.status === 'active' ? 'info' : 'danger'}">${v.status}</span>
        </td>
        <td>
          <button class="btn btn-secondary btn-print-v" data-code="${v.code}" style="padding: 4px 10px; font-size: 11px;"><i class="fa-solid fa-print"></i> Print</button>
        </td>
      </tr>
    `).join('') : emptyRow(6, filter ? 'No vouchers match your search.' : 'No vouchers generated yet.');

    document.querySelectorAll('.btn-print-v').forEach(b => {
      b.addEventListener('click', () => {
        const code = b.getAttribute('data-code');
        const voucher = state.vouchers.find(item => item.code === code);
        document.getElementById('prev-tp-code').textContent = code;
        document.getElementById('prev-tp-profile').textContent = `Profile: ${voucher?.profile || '—'}`;
        document.getElementById('prev-tp-price').textContent = `Price: ${formatMoney(voucher?.price || 0)}`;
        document.getElementById('prev-tp-date').textContent = `Date: ${voucher?.createdAt || new Date().toLocaleString()}`;
        document.getElementById('modal-thermal').classList.add('active');
      });
    });
  };

  const renderCloudQueue = () => {
    const tbody = document.getElementById('cloud-queue-table-body');
    if (!tbody) return;
    tbody.innerHTML = state.cloudQueue.length ? state.cloudQueue.map(q => `
      <tr>
        <td><code>${q.id}</code></td>
        <td><span class="badge badge-info">${q.resourceType}</span></td>
        <td>${q.resourceId}</td>
        <td><strong>${q.operation}</strong></td>
        <td><code>${q.idempotencyKey}</code></td>
        <td>${q.attempts}</td>
        <td><span class="badge badge-${q.status === 'completed' ? 'success' : q.status === 'failed' ? 'danger' : 'warning'}">${q.status}</span></td>
      </tr>
    `).join('') : emptyRow(7, 'Sync queue is empty.');

    const pending = state.cloudQueue.filter(q => q.status === 'pending').length;
    const badge = document.getElementById('queue-status-badge');
    if (badge) badge.textContent = `${pending} Pending`;
  };

  const renderSummary = () => {
    const onlineRouters = state.routers.filter(r => r.status === 'online').length;
    const sales = salesRecords();
    const revenue = sales.reduce((total, sale) => total + saleAmount(sale), 0);
    const set = (id, value) => {
      const element = document.getElementById(id);
      if (element) element.textContent = value;
    };
    set('kpi-revenue', formatMoney(revenue));
    const revenueStatus = document.getElementById('kpi-revenue-change');
    if (revenueStatus) revenueStatus.innerHTML = `<i class="fa-solid fa-coins"></i> ${sales.length ? `${sales.length} completed transaction${sales.length === 1 ? '' : 's'}` : 'No completed sales'}`;
    set('kpi-routers', `${onlineRouters} / ${state.routers.length}`);
    set('kpi-users', String(state.hotspotUsers.length));
    const pendingSync = state.cloudQueue.filter(q => q.status === 'pending').length;
    set('kpi-pending-sync', String(pendingSync));
    const setStatus = (id, icon, value) => {
      const element = document.getElementById(id);
      if (element) element.innerHTML = `<i class="fa-solid ${icon}"></i> ${value}`;
    };
    setStatus('kpi-router-health', 'fa-circle-check', state.routers.length === 0
      ? 'No routers connected'
      : `${onlineRouters} online`);
    setStatus('kpi-user-change', 'fa-users', state.hotspotUsers.length === 0
      ? 'No users yet'
      : `${state.hotspotUsers.length} provisioned`);
    setStatus('kpi-sync-health', 'fa-clock', pendingSync === 0
      ? 'Queue is clear'
      : `${pendingSync} pending`);
    const priceLabel = document.getElementById('voucher-price-label');
    if (priceLabel) priceLabel.textContent = `Price (${currentCurrency()})`;
  };

  const setupGuideCard = document.getElementById('getting-started-card');
  const renderSetupGuide = () => {
    if (!setupGuideCard) return;
    const dismissed = localStorage.getItem('wirespot_setup_guide_dismissed') === 'true';
    const complete = state.routers.length > 0 && state.vouchers.length > 0 &&
      Boolean(JSON.parse(localStorage.getItem('wirespot_web_cloud_config') || '{}').url);
    setupGuideCard.style.display = dismissed || complete ? 'none' : 'block';
  };
  setupGuideCard?.querySelectorAll('[data-setup-tab]').forEach(button => {
    button.addEventListener('click', () => {
      document.querySelector(`[data-tab="${button.dataset.setupTab}"]`)?.click();
    });
  });
  document.getElementById('btn-dismiss-getting-started')?.addEventListener('click', () => {
    localStorage.setItem('wirespot_setup_guide_dismissed', 'true');
    renderSetupGuide();
  });

  // Initial Renders
  renderEvents();
  renderRouters();
  renderHotspotUsers();
  renderUserProfiles();
  renderSessions();
  renderVouchers();
  renderCloudQueue();
  renderWorkspaceOperations();
  renderSummary();
  renderSetupGuide();

  document.getElementById('router-search')?.addEventListener('input', event => {
    routerSearch = event.target.value.trim().toLowerCase();
    renderRouters();
  });
  document.getElementById('router-vendor-filter')?.addEventListener('change', event => {
    routerVendor = event.target.value;
    renderRouters();
  });
  document.getElementById('search-hotspot-user')?.addEventListener('input', event => {
    hotspotUserSearch = event.target.value.trim().toLowerCase();
    renderHotspotUsers();
  });

  // ─── Live Search Filter ───
  const vSearch = document.getElementById('voucher-search');
  if (vSearch) {
    vSearch.addEventListener('input', (e) => renderVouchers(e.target.value));
  }

  const uSearch = document.getElementById('search-hotspot-user');
  if (uSearch) {
    uSearch.addEventListener('input', (e) => {
      const filter = e.target.value.toLowerCase();
      const rows = document.querySelectorAll('#hotspot-users-table-body tr');
      rows.forEach(r => {
        const text = r.textContent.toLowerCase();
        r.style.display = text.includes(filter) ? '' : 'none';
      });
    });
  }

  // ─── Voucher Batch Generation ───
  const vForm = document.getElementById('voucher-form');
  if (vForm) {
    vForm.addEventListener('submit', (e) => {
      e.preventDefault();
      if (!guardWebPermission('sellVouchers')) return;
      const profile = document.getElementById('v-profile').value;
      const quantity = parseInt(document.getElementById('v-quantity').value) || 5;
      const price = parseFloat(document.getElementById('v-price').value) || 2.50;
      const prefix = document.getElementById('v-prefix').value || 'WS';

      const now = new Date().toISOString().replace('T', ' ').substring(0, 16);

      for (let i = 0; i < quantity; i++) {
        const rand = Math.floor(1000 + Math.random() * 9000);
        state.vouchers.unshift({
          code: `${prefix}-${rand}`,
          profile: profile,
          price: price,
          createdAt: now,
          status: 'unused'
        });
      }

      state.events.unshift({
        time: new Date().toTimeString().substring(0, 8),
        source: 'VoucherService',
        desc: `Generated batch of ${quantity} vouchers (${profile})`,
        status: 'success'
      });

      saveState();
      renderVouchers();
      renderEvents();
      showToast(`Successfully generated ${quantity} vouchers!`, 'success');
    });
  }

  // ─── Modal Event Handlers ───
  const setupModal = (btnOpenId, modalId, btnCloseId) => {
    const btnOpen = document.getElementById(btnOpenId);
    const modal = document.getElementById(modalId);
    const btnClose = document.getElementById(btnCloseId);

    if (btnOpen && modal) {
      btnOpen.addEventListener('click', () => {
        if (btnOpenId === 'btn-open-wizard' && !guardWebPermission('routerManagement')) return;
        modal.classList.add('active');
      });
    }
    if (btnClose && modal) {
      btnClose.addEventListener('click', () => modal.classList.remove('active'));
    }
    if (modal) {
      modal.addEventListener('click', (e) => {
        if (modal.id === 'modal-auth' && !localStorage.getItem('wirespot_web_session')) return;
        if (e.target === modal) modal.classList.remove('active');
      });
    }
  };

  setupModal('btn-open-wizard', 'modal-wizard', 'btn-close-wizard');
  setupModal('btn-open-auth', 'modal-auth', 'btn-close-auth');
  setupModal('btn-open-thermal', 'modal-thermal', 'btn-close-thermal');
  setupModal(null, 'modal-cli', 'btn-close-cli');

  // ─── Functional router setup wizard ───
  let wizardStep = 1;
  let wizardPreset = 'cafe';
  const wizardPresetValues = {
    cafe: { title: 'Café & Restaurant', description: 'A clear guest welcome page with a short access pass.', brand: 'Welcome to WireSpot Wi‑Fi', copy: 'Connect in a few seconds. Ask staff for an access code.', ssid: 'WireSpot_Guest_WiFi', packageName: 'Café 1Hour Pass', speed: 3, duration: 60 },
    hotel: { title: 'Hotel & Resort', description: 'A polished guest portal for room and visitor access.', brand: 'Welcome to your stay', copy: 'Use your room or visitor access code to continue.', ssid: 'WireSpot_Hotel_WiFi', packageName: 'Hotel 24Hour Pass', speed: 10, duration: 1440 },
    school: { title: 'School & Campus', description: 'A simple sign-in page with safer student bandwidth limits.', brand: 'Campus Wi‑Fi', copy: 'Sign in with your student or staff access details.', ssid: 'WireSpot_Campus_WiFi', packageName: 'Student Daily Pass', speed: 5, duration: 1440 },
    retail: { title: 'Retail & Business', description: 'A quick promotional page for short visits and customers.', brand: 'Welcome to our guest Wi‑Fi', copy: 'Get online while you shop, dine, or work with us.', ssid: 'WireSpot_Free_WiFi', packageName: 'Retail 30Minute Pass', speed: 5, duration: 30 },
    apartment: { title: 'Apartment & Estate', description: 'Resident-friendly access with longer validity and fair sharing.', brand: 'Resident network', copy: 'Enter your resident access code to connect securely.', ssid: 'WireSpot_Residents', packageName: 'Resident 7Day Pass', speed: 8, duration: 10080 },
    event: { title: 'Event & Pop-up', description: 'A fast, low-friction welcome page for temporary venues.', brand: 'Welcome to the event', copy: 'Enter the guest code provided by the event team.', ssid: 'WireSpot_Event_WiFi', packageName: 'Event 2Hour Pass', speed: 5, duration: 120 },
    isp: { title: 'Community ISP', description: 'A subscriber portal designed for monthly hotspot operations.', brand: 'Connect to your community ISP', copy: 'Use your subscriber username and password to continue.', ssid: 'WireSpot_Community', packageName: 'Monthly Subscriber', speed: 10, duration: 43200 }
  };
  const showWizardStep = step => {
    wizardStep = step;
    document.querySelectorAll('.wizard-pane').forEach((pane, index) => pane.style.display = index + 1 === step ? 'block' : 'none');
    document.querySelectorAll('.wizard-step').forEach((item, index) => item.classList.toggle('active', index + 1 === step));
  };
  document.querySelectorAll('.preset-card').forEach(card => card.addEventListener('click', () => {
    document.querySelectorAll('.preset-card').forEach(item => item.classList.remove('selected'));
    card.classList.add('selected'); wizardPreset = card.dataset.preset;
    const values = wizardPresetValues[wizardPreset];
    document.getElementById('wiz-ssid').value = values.ssid;
    document.getElementById('wiz-package-name').value = values.packageName;
    document.getElementById('wiz-speed-limit').value = values.speed;
    document.getElementById('wiz-duration').value = values.duration;
    document.getElementById('wiz-preview-title').textContent = values.title;
    document.getElementById('wiz-preview-description').textContent = values.description;
    document.getElementById('wiz-preview-brand').textContent = values.brand;
    document.getElementById('wiz-preview-copy').textContent = values.copy;
  }));
  document.getElementById('btn-wiz-next-1')?.addEventListener('click', () => showWizardStep(2));
  document.getElementById('btn-wiz-back-2')?.addEventListener('click', () => showWizardStep(1));
  const updateWanFields = () => {
    const mode = document.getElementById('wiz-wan-mode')?.value || 'none';
    const fields = document.getElementById('wiz-pppoe-fields');
    const staticFields = document.getElementById('wiz-static-fields');
    if (fields) fields.style.display = mode === 'pppoe' ? 'grid' : 'none';
    if (staticFields) staticFields.style.display = mode === 'static' ? 'grid' : 'none';
  };
  document.getElementById('wiz-wan-mode')?.addEventListener('change', updateWanFields);
  updateWanFields();
  document.getElementById('wiz-bridge-enabled')?.addEventListener('change', event => {
    const fields = document.getElementById('wiz-bridge-fields');
    if (fields) fields.style.display = event.target.checked ? 'block' : 'none';
  });
  document.getElementById('btn-wiz-next-2')?.addEventListener('click', () => {
    const host = document.getElementById('wiz-router-host').value.trim();
    if (!host) { showToast('Enter the router IP address or hostname.', 'error'); return; }
    showWizardStep(3);
  });
  document.getElementById('btn-wiz-back-3')?.addEventListener('click', () => showWizardStep(2));
  document.getElementById('btn-wiz-next-3')?.addEventListener('click', () => {
    const vendorKey = document.getElementById('wiz-router-vendor').value;
    const vendor = document.getElementById('wiz-router-vendor').selectedOptions[0].text;
    const host = document.getElementById('wiz-router-host').value.trim();
    const port = document.getElementById('wiz-router-port').value || '8728';
    const ssid = document.getElementById('wiz-ssid').value.trim() || 'WireSpot_Guest_WiFi';
    const profile = document.getElementById('wiz-package-name').value.trim() || 'WireSpot Guest Pass';
    const speed = document.getElementById('wiz-speed-limit').value || '3';
    const duration = document.getElementById('wiz-duration').value || '60';
    const wanMode = document.getElementById('wiz-wan-mode')?.value || 'none';
    const pppoeEnabled = wanMode === 'pppoe';
    const pppoeInterface = document.getElementById('wiz-pppoe-interface')?.value.trim() || 'ether1';
    const pppoeUser = document.getElementById('wiz-pppoe-user')?.value.trim() || '';
    const pppoePass = document.getElementById('wiz-pppoe-pass')?.value || '';
    const staticAddress = document.getElementById('wiz-static-address')?.value.trim() || '';
    const staticGateway = document.getElementById('wiz-static-gateway')?.value.trim() || '';
    const staticDns = document.getElementById('wiz-static-dns')?.value.trim() || '1.1.1.1,8.8.8.8';
    const bridgeEnabled = document.getElementById('wiz-bridge-enabled')?.checked === true;
    const bridgeName = document.getElementById('wiz-bridge-name')?.value.trim() || 'bridge-wirespot';
    const bridgeAddress = document.getElementById('wiz-bridge-address')?.value.trim() || '10.10.0.1/24';
    const bridgePool = document.getElementById('wiz-bridge-pool')?.value.trim() || '10.10.0.10-10.10.0.254';
    const bridgePorts = [...document.querySelectorAll('#wiz-bridge-ports input:checked')].map(input => input.value);
    if (bridgeEnabled && bridgePorts.length < 1) {
      showToast('Select at least one LAN port for the hotspot bridge.', 'error');
      return;
    }
    if (pppoeEnabled && (!pppoeUser || !pppoePass)) {
      showToast('Enter the ISP PPPoE username and password.', 'error');
      return;
    }
    if (wanMode === 'static' && (!staticAddress || !staticGateway)) {
      showToast('Enter the static WAN IP/CIDR and default gateway.', 'error');
      return;
    }
    const pppoeCommands = pppoeEnabled
      ? `\n/interface pppoe-client add name=pppoe-wan interface="${pppoeInterface}" user="${pppoeUser}" password="${pppoePass}" add-default-route=yes use-peer-dns=yes disabled=no\n/ip firewall nat add chain=srcnat out-interface=pppoe-wan action=masquerade comment="WireSpot PPPoE WAN"`
      : '';
    const wanCommands = wanMode === 'dhcp'
      ? `\n/ip dhcp-client add interface="${pppoeInterface}" add-default-route=yes use-peer-dns=yes disabled=no\n/ip firewall nat add chain=srcnat out-interface="${pppoeInterface}" action=masquerade comment="WireSpot DHCP WAN"`
      : wanMode === 'static'
        ? `\n/ip address add address="${staticAddress}" interface="${pppoeInterface}"\n/ip route add dst-address=0.0.0.0/0 gateway="${staticGateway}"\n/ip dns set servers="${staticDns}" allow-remote-requests=yes\n/ip firewall nat add chain=srcnat out-interface="${pppoeInterface}" action=masquerade comment="WireSpot static WAN"`
        : '';
    const bridgeCommands = bridgeEnabled && vendorKey === 'mikrotik'
      ? `\n# Create the LAN bridge and attach the selected hotspot ports\n/interface bridge add name="${bridgeName}" protocol-mode=rstp\n${bridgePorts.map(interfaceName => `/interface bridge port add bridge="${bridgeName}" interface="${interfaceName}"`).join('\n')}\n/ip address add address="${bridgeAddress}" interface="${bridgeName}"\n/ip pool add name="wirespot-pool" ranges="${bridgePool}"\n/ip dhcp-server add name="wirespot-dhcp" interface="${bridgeName}" address-pool="wirespot-pool" disabled=no`
      : '';
    const script = vendorKey === 'mikrotik'
      ? `# WireSpot MikroTik RouterOS hotspot setup\n# Target: ${host}:${port}\n# Review commands and apply them in a trusted RouterOS terminal.\n/interface wireless set [ find default-name=wlan1 ] ssid="${ssid}"\n/ip hotspot user profile add name="${profile}" rate-limit="${speed}M/${speed}M" session-timeout=${duration}m\n/ip service set api disabled=no port=${port}`
      : `# WireSpot ${vendor} connection profile\n# Target: ${host}:${port}\n# This vendor is managed through its controller/API connector.\n# Save this router, then configure credentials in the secure mobile app or cloud backend.\n# Hotspot profile: ${profile}\n# Speed: ${speed} Mbps · Duration: ${duration} minutes`;
    document.getElementById('wiz-script-preview').value = script + bridgeCommands + (vendorKey === 'mikrotik' ? wanCommands + pppoeCommands : '');
    document.getElementById('wiz-script-preview').dataset.bridgeEnabled = String(bridgeEnabled);
    document.getElementById('wiz-script-preview').dataset.bridgeName = bridgeName;
    document.getElementById('wiz-script-preview').dataset.bridgePorts = bridgePorts.join(',');
    showWizardStep(4);
  });
  document.getElementById('btn-wiz-back-4')?.addEventListener('click', () => showWizardStep(3));
  document.getElementById('btn-wiz-deploy')?.addEventListener('click', async () => {
    if (!guardWebPermission('routerManagement')) return;
    const vendor = document.getElementById('wiz-router-vendor').selectedOptions[0].text;
    const host = document.getElementById('wiz-router-host').value.trim();
    const port = Number(document.getElementById('wiz-router-port').value) || 8728;
    const script = document.getElementById('wiz-script-preview')?.value || '';
    const router = { id: `router_${host.replace(/[^a-z0-9]+/gi, '_')}`, name: `${vendor.split(' / ')[0]}-${host}`, vendor, ip: host, port, status: 'configured', users: 0, hotspotProfile: document.getElementById('wiz-package-name').value.trim(), wanMode: document.getElementById('wiz-wan-mode')?.value || 'none', bridgeName: document.getElementById('wiz-bridge-name')?.value.trim() || '', bridgePorts: [...document.querySelectorAll('#wiz-bridge-ports input:checked')].map(input => input.value), setupCommands: script };
    const existing = state.routers.findIndex(item => item.ip === host);
    if (existing >= 0) state.routers[existing] = { ...state.routers[existing], ...router };
    else state.routers.push(router);
    state.events.unshift({ time: new Date().toTimeString().substring(0, 8), source: 'SetupWizard', desc: `Saved ${vendor} router configuration for ${host}`, status: 'success' });
    saveState(); renderRouters(); renderEvents(); renderSummary(); renderSetupGuide();
    const cloudConfig = readCloudConfig?.();
    if (cloudConfig?.url && cloudConfig.token) {
      try {
        await syncRouterInventory();
        if (vendor.toLowerCase().includes('mikrotik') && script) {
          const commands = script.split('\n').map(command => command.trim()).filter(command => command && !command.startsWith('#'));
          const result = await cloudRequest('api/v1/commands/pending', { method: 'POST', body: JSON.stringify({ targetResourceId: router.id || host, type: 'router_script', params: { commands, host, port, source: 'setup_wizard' } }) });
          state.events.unshift({ time: new Date().toTimeString().substring(0, 8), source: 'SetupWizard', desc: `Queued bridge, WAN, DHCP, and hotspot configuration (${result.id})`, status: 'info' });
          saveState(); renderEvents();
          showToast('Router saved and the setup plan was queued for the mobile agent.', 'success');
        }
        else showToast(`Router saved locally and synced to WireSpot Cloud.`, 'success');
      } catch (error) {
        showToast(`Router saved locally; cloud sync failed: ${error.message}`, 'error');
      }
    }
    document.getElementById('modal-wizard').classList.remove('active');
    showWizardStep(1);
    if (!cloudConfig?.url || !cloudConfig.token) showToast(`Router configuration saved for ${host}.`, 'success');
  });

  // ─── Auth Form Handler ───
  const tabAuthLogin = document.getElementById('tab-auth-login');
  const tabAuthToken = document.getElementById('tab-auth-token');
  const tabAuthReg = document.getElementById('tab-auth-register');
  const formLogin = document.getElementById('form-auth-login');
  const formToken = document.getElementById('form-auth-token');
  const formReg = document.getElementById('form-auth-register');
  const formRecovery = document.getElementById('form-auth-recovery');

  const savedAccount = localStorage.getItem('wirespot_web_account');
  const account = savedAccount ? JSON.parse(savedAccount) : null;
  const userName = document.getElementById('current-user-name');
  const userEmail = document.getElementById('current-user-email');
  const updateAccountHeader = profile => {
    if (!profile) return;
    if (userName) userName.textContent = profile.organization || 'WireSpot Operator';
    if (userEmail) {
      const role = profile.role ? ` · ${String(profile.role).toLowerCase()}` : '';
      userEmail.textContent = `${profile.email || 'Signed in'}${role}`;
    }
  };
  if (account) {
    updateAccountHeader(account);
  } else if (localStorage.getItem('wirespot_web_session')) {
    updateAccountHeader({ organization: 'WireSpot Operator', email: 'Signed in' });
  }
  const authModal = document.getElementById('modal-auth');
  const authClose = document.getElementById('btn-close-auth');
  const authSubtitle = document.getElementById('auth-subtitle');
  const signOutButton = document.getElementById('btn-signout');
  const generatedCredentials = document.getElementById('auth-generated-credentials');
  const generatedOrg = document.getElementById('auth-generated-org');
  const generatedToken = document.getElementById('auth-generated-token');

  // Keep the dashboard's affordances consistent with the Flutter permission
  // matrix. These checks are UX safeguards only; every mutating API endpoint
  // still validates the role carried by the authenticated session token.
  const webRole = () => {
    try {
      const session = JSON.parse(localStorage.getItem('wirespot_web_session') || '{}');
      const account = JSON.parse(localStorage.getItem('wirespot_web_account') || '{}');
      return String(session.role || account.role || 'owner').trim().toLowerCase();
    } catch (_) {
      return 'owner';
    }
  };
  const webCan = permission => {
    const role = webRole();
    if (permission === 'routerManagement') return ['owner', 'manager', 'admin'].includes(role);
    if (permission === 'commandExecution') return ['owner', 'manager', 'admin', 'operator'].includes(role);
    if (permission === 'cloudBackup') return ['owner', 'admin'].includes(role);
    if (permission === 'financialReports') return ['owner', 'manager', 'admin'].includes(role);
    if (permission === 'sellVouchers') return role !== 'viewer';
    if (permission === 'disconnectSessions') return ['owner', 'manager', 'admin', 'operator'].includes(role);
    return true;
  };
  const guardWebPermission = permission => {
    if (webCan(permission)) return true;
    showToast(`Your ${webRole()} role does not have permission for this action.`, 'error');
    return false;
  };
  const setPermissionState = (element, allowed, label) => {
    if (!element) return;
    element.disabled = !allowed;
    element.setAttribute('aria-disabled', String(!allowed));
    if (!allowed) element.title = label;
  };
  const applyWebPermissions = () => {
    const reportsAllowed = webCan('financialReports');
    const reportsNav = document.querySelector('[data-tab="tab-reports"]');
    const reportsSection = document.getElementById('tab-reports');
    if (reportsNav) {
      reportsNav.style.display = reportsAllowed ? '' : 'none';
      reportsNav.setAttribute('aria-hidden', String(!reportsAllowed));
    }
    if (reportsSection) {
      reportsSection.style.display = reportsAllowed ? '' : 'none';
      reportsSection.setAttribute('aria-hidden', String(!reportsAllowed));
    }
    const restricted = [
      ['#btn-add-router', 'routerManagement'],
      ['#btn-wiz-deploy', 'routerManagement'],
      ['#btn-send-cli', 'commandExecution'],
      ['#btn-trigger-sync', 'cloudBackup'],
      ['#btn-restore-backup', 'cloudBackup'],
      ['#btn-export-excel', 'financialReports'],
      ['#btn-export-json', 'financialReports'],
      ['#btn-export-pdf', 'financialReports'],
      ['#btn-add-hotspot-user', 'routerManagement'],
      ['#btn-add-user-profile', 'routerManagement'],
      ['#btn-refresh-sessions', 'disconnectSessions'],
    ];
    restricted.forEach(([selector, permission]) => {
      setPermissionState(document.querySelector(selector), webCan(permission), `Restricted for the ${webRole()} role`);
    });
    document.querySelectorAll('.btn-edit-router, .btn-reboot, .btn-delete-router, .btn-edit-profile, .btn-delete-profile, .btn-reset-user, .btn-del-user')
      .forEach(button => setPermissionState(button, webCan('routerManagement'), `Restricted for the ${webRole()} role`));
    document.querySelectorAll('.btn-kick').forEach(button => setPermissionState(button, webCan('disconnectSessions'), `Restricted for the ${webRole()} role`));
    const voucherSubmit = document.querySelector('#voucher-form button[type="submit"]');
    setPermissionState(voucherSubmit, webCan('sellVouchers'), `Restricted for the ${webRole()} role`);
  };
  const showGeneratedCredentials = (config) => {
    if (generatedOrg) generatedOrg.textContent = config.organizationId || '';
    if (generatedToken) generatedToken.textContent = config.token || '';
    const apiInput = document.getElementById('cloud-api-url');
    const orgInput = document.getElementById('cloud-org-id');
    const tokenInput = document.getElementById('cloud-token');
    if (apiInput) apiInput.value = config.url || '';
    if (orgInput) orgInput.value = config.organizationId || '';
    if (tokenInput) tokenInput.value = config.token || '';
    if (typeof renderCloudCredentials === 'function') renderCloudCredentials();
    if (generatedCredentials) generatedCredentials.style.display = 'block';
    let profile = null;
    try {
      profile = JSON.parse(localStorage.getItem('wirespot_web_account') || 'null');
    } catch (_) {
      profile = null;
    }
    updateAccountHeader(profile || { organization: config.organizationId, email: 'Signed in' });
    if (config.url && config.token) {
      const syncLabel = document.getElementById('sync-status-label');
      if (syncLabel) syncLabel.textContent = 'Cloud connected';
    }
    [formLogin, formToken, formReg, formRecovery].forEach(form => { if (form) form.style.display = 'none'; });
    [tabAuthLogin, tabAuthToken, tabAuthReg].forEach(tab => { if (tab) tab.style.display = 'none'; });
    if (authSubtitle) authSubtitle.textContent = 'Your account is connected.';
    applyWebPermissions();
  };
  document.getElementById('btn-auth-continue')?.addEventListener('click', () => {
    authModal?.classList.remove('active');
  });
  const openAuth = (firstRun) => {
    if (firstRun) {
      tabAuthReg?.click();
      if (authSubtitle) authSubtitle.textContent = 'Create an account to get started.';
      if (authClose) authClose.style.display = 'none';
    } else {
      tabAuthLogin?.click();
      if (authSubtitle) authSubtitle.textContent = 'Sign in to sync your workspace.';
      if (authClose && !localStorage.getItem('wirespot_web_session')) authClose.style.display = 'none';
    }
    if (signOutButton) signOutButton.style.display = localStorage.getItem('wirespot_web_session') ? 'block' : 'none';
    authModal?.classList.add('active');
  };
  // The header Account action must reopen the real auth flow, rather than
  // only toggling the modal shell (which used to show a stale credentials
  // panel after the first sign-in).
  document.getElementById('btn-open-auth')?.addEventListener('click', () => {
    openAuth(false);
  });

  // Do not trust an orphaned browser session. Older builds stored the account
  // profile separately from the API token, which left the dashboard looking
  // signed in while every cloud request was unauthenticated.
  const storedSession = localStorage.getItem('wirespot_web_session');
  let storedCloudConfig = {};
  try {
    storedCloudConfig = JSON.parse(localStorage.getItem('wirespot_web_cloud_config') || '{}');
  } catch (_) {
    storedCloudConfig = {};
  }
  const hasValidCloudSession = Boolean(
    storedSession && storedCloudConfig.url && storedCloudConfig.token,
  );
  if (!hasValidCloudSession) openAuth(!savedAccount);
  applyWebPermissions();

  const showAuthForm = (activeTab, activeForm) => {
    // showGeneratedCredentials hides the auth controls after sign-in. Restore
    // them whenever the dialog is opened again so sign-out, account switching,
    // and recovery never leave the user without a login form.
    [tabAuthLogin, tabAuthToken, tabAuthReg].forEach(tab => {
      if (!tab) return;
      tab.style.display = '';
      tab.classList.toggle('active', tab === activeTab);
    });
    if (generatedCredentials) generatedCredentials.style.display = 'none';
    [formLogin, formToken, formReg, formRecovery].forEach(form => { if (form) form.style.display = form === activeForm ? 'block' : 'none'; });
  };
  if (tabAuthLogin && tabAuthReg) {
    tabAuthLogin.addEventListener('click', () => {
      showAuthForm(tabAuthLogin, formLogin);
    });

    tabAuthToken?.addEventListener('click', () => showAuthForm(tabAuthToken, formToken));

    tabAuthReg.addEventListener('click', () => {
      showAuthForm(tabAuthReg, formReg);
    });
  }

  document.querySelectorAll('.password-toggle').forEach(button => button.addEventListener('click', () => {
    const input = document.getElementById(button.dataset.target);
    if (!input) return;
    input.type = input.type === 'password' ? 'text' : 'password';
    button.setAttribute('aria-label', input.type === 'password' ? 'Show password' : 'Hide password');
    const icon = button.querySelector('i');
    if (icon) icon.className = input.type === 'password' ? 'fa-solid fa-eye' : 'fa-solid fa-eye-slash';
  }));

  document.getElementById('btn-forgot-password')?.addEventListener('click', () => {
    if (authSubtitle) authSubtitle.textContent = 'Recover access to your workspace.';
    showAuthForm(null, formRecovery);
  });
  document.getElementById('btn-back-to-login')?.addEventListener('click', () => {
    if (authSubtitle) authSubtitle.textContent = 'Sign in to sync your workspace.';
    showAuthForm(tabAuthLogin, formLogin);
  });

  if (formLogin) {
    formLogin.addEventListener('submit', async (e) => {
      e.preventDefault();
      const email = document.getElementById('auth-email-login').value;
      const password = document.getElementById('auth-pass-login').value;
      const configured = JSON.parse(localStorage.getItem('wirespot_web_cloud_config') || '{}');
      const baseUrl = (configured.url || defaultApiBaseUrl).replace(/\/$/, '');
      try {
        const response = await fetch(`${baseUrl}/api/v1/auth/login`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({
            email,
            password,
            organizationId: configured.organizationId || undefined
          })
        });
        const payload = await response.json().catch(() => ({}));
        if (!response.ok) throw new Error(payload.error || `Sign in failed (${response.status}).`);
        const user = payload.user || {};
        const config = {
          url: baseUrl,
          organizationId: user.organizationId || configured.organizationId || `org_${email.split('@')[0]}`,
          token: payload.accessToken || ''
        };
        if (!config.token) throw new Error('The backend did not return an access token.');
        const role = String(user.role || 'owner').toLowerCase();
        localStorage.setItem('wirespot_web_account', JSON.stringify({ organization: user.organizationName || config.organizationId, email, role }));
        localStorage.setItem('wirespot_web_cloud_config', JSON.stringify(config));
        localStorage.setItem('wirespot_web_session', JSON.stringify({ email, organizationId: config.organizationId, role, signedInAt: Date.now() }));
        showGeneratedCredentials(config);
        await hydrateFromCloud();
        showToast(`Signed in as ${email}. Cloud sync is ready.`, 'success');
      } catch (error) {
        showToast(error.message || 'Unable to sign in.', 'error');
      }
    });
  }

  if (formReg) {
    formReg.addEventListener('submit', async (e) => {
      e.preventDefault();
      const org = document.getElementById('auth-org-reg').value;
      const email = document.getElementById('auth-email-reg').value;
      const password = document.getElementById('auth-pass-reg').value;
      const configured = JSON.parse(localStorage.getItem('wirespot_web_cloud_config') || '{}');
      const baseUrl = (configured.url || defaultApiBaseUrl).replace(/\/$/, '');
      try {
        const response = await fetch(`${baseUrl}/api/v1/auth/register`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ organizationName: org, email, password })
        });
        const payload = await response.json().catch(() => ({}));
        if (!response.ok) throw new Error(payload.error || `Account creation failed (${response.status}).`);
        const user = payload.user || {};
        const generatedConfig = {
          url: baseUrl,
          organizationId: user.organizationId || `org_${org.toLowerCase().replace(/[^a-z0-9]+/g, '_')}`,
          token: payload.accessToken || ''
        };
        if (!generatedConfig.token) throw new Error('The backend did not return an access token.');
        const role = String(user.role || 'owner').toLowerCase();
        localStorage.setItem('wirespot_web_account', JSON.stringify({ organization: org, email, role }));
        localStorage.setItem('wirespot_web_session', JSON.stringify({ email, organizationId: generatedConfig.organizationId, role, signedInAt: Date.now() }));
        localStorage.setItem('wirespot_web_cloud_config', JSON.stringify(generatedConfig));
        showGeneratedCredentials(generatedConfig);
        await hydrateFromCloud();
        showToast(`Account created for ${org}. Cloud sync is ready.`, 'success');
      } catch (error) {
        showToast(error.message || 'Unable to create the account.', 'error');
      }
    });
  }

  if (formToken) {
    formToken.addEventListener('submit', async (e) => {
      e.preventDefault();
      const organizationId = document.getElementById('auth-org-token').value.trim();
      const token = document.getElementById('auth-access-token').value.trim();
      const configured = JSON.parse(localStorage.getItem('wirespot_web_cloud_config') || '{}');
      const baseUrl = (configured.url || defaultApiBaseUrl).replace(/\/$/, '');
      try {
        const response = await fetch(`${baseUrl}/api/v1/auth/me`, {
          headers: { Authorization: `Bearer ${token}`, 'X-WireSpot-Organization': organizationId }
        });
        const payload = await response.json().catch(() => ({}));
        if (!response.ok) throw new Error(payload.error || `Access token was rejected (${response.status}).`);
        const user = payload.user || {};
        const resolvedOrganizationId = user.organizationId || organizationId;
        const role = String(user.role || 'viewer').toLowerCase();
        localStorage.setItem('wirespot_web_cloud_config', JSON.stringify({ url: baseUrl, organizationId: resolvedOrganizationId, token }));
        localStorage.setItem('wirespot_web_session', JSON.stringify({ organizationId: resolvedOrganizationId, role, signedInAt: Date.now(), method: 'token' }));
        localStorage.setItem('wirespot_web_account', JSON.stringify({ organization: resolvedOrganizationId, email: 'Token workspace', role }));
        document.getElementById('modal-auth').classList.remove('active');
        showToast(`Workspace connected as ${role}. Cloud sync is ready.`, 'success');
        applyWebPermissions();
        window.location.reload();
      } catch (error) {
        showToast(error.message || 'Unable to connect this workspace.', 'error');
      }
    });
  }

  if (formRecovery) {
    formRecovery.addEventListener('submit', async (e) => {
      e.preventDefault();
      const email = document.getElementById('auth-email-recovery').value.trim();
      const configured = JSON.parse(localStorage.getItem('wirespot_web_cloud_config') || '{}');
      const baseUrl = (configured.url || defaultApiBaseUrl).replace(/\/$/, '');
      try {
        const response = await fetch(`${baseUrl}/api/v1/auth/recover`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email }) });
        const payload = await response.json().catch(() => ({}));
        if (!response.ok) throw new Error(payload.error || `Recovery request failed (${response.status}).`);
        showToast(payload.message || 'Recovery request received.', 'success');
        showAuthForm(tabAuthLogin, formLogin);
      } catch (error) {
        showToast(error.message || 'Unable to request account recovery.', 'error');
      }
    });
  }

  // ─── Cloud Sync Actions ───
  const cloudConfigKey = 'wirespot_web_cloud_config';
  const cloudConfig = JSON.parse(localStorage.getItem(cloudConfigKey) || '{}');
  const cloudUrlInput = document.getElementById('cloud-api-url');
  const cloudOrgInput = document.getElementById('cloud-org-id');
  const cloudTokenInput = document.getElementById('cloud-token');
  const cloudOrgDisplay = document.getElementById('cloud-org-display');
  const cloudTokenDisplay = document.getElementById('cloud-token-display');
  if (cloudUrlInput) cloudUrlInput.value = cloudConfig.url || '';
  if (cloudOrgInput) cloudOrgInput.value = cloudConfig.organizationId || '';
  if (cloudTokenInput) cloudTokenInput.value = cloudConfig.token || '';
  const renderCloudCredentials = () => {
    if (cloudOrgDisplay) cloudOrgDisplay.textContent = cloudOrgInput?.value || 'Sign in to generate';
    if (cloudTokenDisplay) cloudTokenDisplay.textContent = cloudTokenInput?.value || 'Sign in to generate';
  };
  renderCloudCredentials();
  document.querySelectorAll('.btn-copy-credential').forEach(button => button.addEventListener('click', async () => {
    const value = document.getElementById(button.dataset.copyTarget)?.textContent || '';
    if (!value || value.startsWith('Sign in')) return;
    await navigator.clipboard?.writeText(value);
    showToast('Credential copied to clipboard.', 'success');
  }));

  const readCloudConfig = () => ({
    url: cloudUrlInput?.value.trim().replace(/\/$/, '') || '',
    organizationId: cloudOrgInput?.value.trim() || '',
    token: cloudTokenInput?.value.trim() || ''
  });
  const updateSyncIndicator = (connected) => {
    const label = document.getElementById('sync-status-label');
    if (label) label.textContent = connected ? 'Cloud connected' : 'Cloud not connected';
  };
  updateSyncIndicator(Boolean(cloudConfig.url && cloudConfig.token));
  const cloudRequest = async (path, options = {}) => {
    const config = readCloudConfig();
    if (!config.url) throw new Error('Set the Cloud API Base URL first.');
    const headers = { 'Content-Type': 'application/json', ...(options.headers || {}) };
    if (config.token) headers.Authorization = `Bearer ${config.token}`;
    if (config.organizationId) headers['X-WireSpot-Organization'] = config.organizationId;
    const response = await fetch(`${config.url}/${path.replace(/^\//, '')}`, { ...options, headers });
    const payload = await response.json().catch(() => ({}));
    if (response.status === 401) {
      // Expired tokens previously left the dashboard looking signed in while
      // every request silently failed. Re-enter the auth flow so the hosted
      // dashboard can recover without manual localStorage cleanup.
      localStorage.removeItem('wirespot_web_session');
      // Keep the organization ID so legacy workspaces reconnect to the same
      // cloud data when the user signs in again.
      localStorage.setItem('wirespot_web_cloud_config', JSON.stringify({
        ...config,
        token: ''
      }));
      openAuth(false);
    }
    if (!response.ok) throw new Error(payload.error || `Cloud request failed (${response.status}).`);
    return payload;
  };

  // Keep router mutations consistent across the browser, mobile app, and API.
  // The API accepts an idempotent inventory merge, so retrying this request is
  // safe and never removes routers created on another device.
  const syncRouterInventory = async () => {
    const config = readCloudConfig();
    if (!config.url || !config.token) return false;
    await cloudRequest('api/v1/routers', {
      method: 'POST',
      body: JSON.stringify({ routers: state.routers })
    });
    return true;
  };

  let cloudHydrationInFlight = false;
  const hydrateFromCloud = async () => {
    if (cloudHydrationInFlight) return false;
    const config = readCloudConfig();
    if (!config.url || !config.token) return false;
    cloudHydrationInFlight = true;
    try {
      let result = null;
      try {
        result = await cloudRequest('api/v1/backup/latest');
      } catch (error) {
        if (!String(error.message || error).includes('(404)')) throw error;
      }
      if (result?.backup) applyCloudBackup(result.backup);
      const telemetry = await cloudRequest('api/v1/telemetry?limit=120').catch(() => null);
      if (Array.isArray(telemetry?.telemetry)) {
        state.telemetry = telemetry.telemetry;
      }
      reconcileRoutersFromTelemetry();
      if (!result?.backup && !telemetry?.telemetry?.length) return false;
      saveState();
      renderRouters(); renderHotspotUsers(); renderUserProfiles(); renderSessions(); renderVouchers(); renderSummary();
      applyWebPermissions();
      updateSyncIndicator(true);
      return true;
    } catch (error) {
      // A brand-new workspace legitimately has no backup yet. The API is
      // still reachable and authenticated in that case, so do not report a
      // disconnected cloud connection just because latest returns 404.
      if (String(error.message || error).includes('(404)')) {
        updateSyncIndicator(true);
        return false;
      }
      updateSyncIndicator(false);
      console.warn('WireSpot cloud hydration failed:', error);
      return false;
    } finally {
      cloudHydrationInFlight = false;
    }
  };

  // A signed-in web dashboard should reflect the shared workspace immediately,
  // without requiring the operator to press Sync Now first.
  void hydrateFromCloud();

  // Keep every open dashboard current without requiring a manual refresh. The
  // tab is paused while hidden to avoid unnecessary requests, then refreshed
  // as soon as the operator returns to it.
  const cloudRefreshIntervalMs = 15_000;
  let cloudRefreshTimer = null;
  const startCloudRefresh = () => {
    if (cloudRefreshTimer) clearInterval(cloudRefreshTimer);
    cloudRefreshTimer = setInterval(() => {
      if (!document.hidden) void hydrateFromCloud();
    }, cloudRefreshIntervalMs);
  };
  startCloudRefresh();
  document.addEventListener('visibilitychange', () => {
    if (!document.hidden) void hydrateFromCloud();
  });

  document.getElementById('btn-save-cloud')?.addEventListener('click', () => {
    const config = readCloudConfig();
    localStorage.setItem(cloudConfigKey, JSON.stringify(config));
    renderCloudCredentials();
    updateSyncIndicator(Boolean(config.url && config.token));
    showToast('Cloud connection saved.', 'success');
  });

  document.getElementById('btn-test-cloud')?.addEventListener('click', async () => {
    try {
      const result = await cloudRequest('health');
      updateSyncIndicator(true);
      if (result.productionReady === true) {
        showToast(`Cloud online and production-ready (${result.authenticationMode || 'configured'}).`, 'success');
      } else {
        const gaps = Array.isArray(result.productionConfigurationGaps)
          ? result.productionConfigurationGaps.join(', ')
          : 'production configuration is incomplete';
        showToast(`Cloud reachable in pilot mode. Complete: ${gaps}.`, 'warning');
      }
    } catch (error) {
      updateSyncIndicator(false);
      showToast(error.message, 'error');
    }
  });

  const enrollmentOutput = document.getElementById('router-enrollment-output');
  const enrollmentActions = document.getElementById('router-enrollment-actions');
  let routerEnrollmentPackage = '';
  document.getElementById('btn-create-router-enrollment')?.addEventListener('click', async event => {
    const button = event.currentTarget;
    button.disabled = true;
    try {
      const packageData = await cloudRequest('api/v1/enrollment/issue', { method: 'POST', body: '{}' });
      routerEnrollmentPackage = JSON.stringify(packageData, null, 2);
      if (enrollmentOutput) {
        enrollmentOutput.hidden = false;
        enrollmentOutput.value = routerEnrollmentPackage;
      }
      if (enrollmentActions) enrollmentActions.style.display = 'flex';
      showToast('Signed router enrollment package created. Keep it private.', 'success');
    } catch (error) {
      showToast(`Enrollment package was not created: ${error.message}`, 'error');
    } finally {
      button.disabled = false;
    }
  });
  document.getElementById('btn-copy-router-enrollment')?.addEventListener('click', async () => {
    if (!routerEnrollmentPackage) return;
    await navigator.clipboard.writeText(routerEnrollmentPackage);
    showToast('Enrollment package copied.', 'success');
  });
  document.getElementById('btn-download-router-enrollment')?.addEventListener('click', () => {
    if (!routerEnrollmentPackage) return;
    const blob = new Blob([routerEnrollmentPackage], { type: 'application/json' });
    const link = document.createElement('a');
    link.href = URL.createObjectURL(blob);
    link.download = 'wirespot-router-enrollment.json';
    link.click();
    URL.revokeObjectURL(link.href);
  });

  const btnTriggerSync = document.getElementById('btn-trigger-sync');
  if (btnTriggerSync) {
    btnTriggerSync.addEventListener('click', async () => {
      if (!guardWebPermission('cloudBackup')) return;
      btnTriggerSync.disabled = true;
      try {
        const localBackup = buildWebBackup();
        let remoteBackup = null;
        try {
          const latest = await cloudRequest('api/v1/backup/latest');
          remoteBackup = latest?.backup || null;
        } catch (error) {
          if (!String(error.message || error).includes('404')) throw error;
        }
        const mergedBackup = mergeCloudBackups(localBackup, remoteBackup);
        await cloudRequest('api/v1/sync/vouchers', {
          method: 'POST',
          body: JSON.stringify({ vouchers: state.vouchers })
        });
        await cloudRequest('api/v1/backup/upload', {
          method: 'POST',
          body: JSON.stringify(mergedBackup)
        });
        applyCloudBackup(mergedBackup);
        state.cloudQueue.forEach(q => q.status = 'completed');
        state.events.unshift({ time: new Date().toTimeString().substring(0, 8), source: 'CloudSyncService', desc: 'Synchronized vouchers and router inventory with WireSpot Cloud', status: 'success' });
        saveState(); renderCloudQueue(); renderEvents(); renderRouters(); renderSummary();
        showToast('Cloud synchronization complete.', 'success');
      } catch (error) {
        updateSyncIndicator(false);
        state.cloudQueue.filter(q => q.status === 'pending').forEach(q => {
          q.status = 'failed';
          q.attempts = (Number(q.attempts) || 0) + 1;
        });
        saveState();
        renderCloudQueue();
  renderSummary();
        showToast(error.message, 'error');
      } finally {
        btnTriggerSync.disabled = false;
      }
    });
  }

  document.getElementById('btn-restore-backup')?.addEventListener('click', async () => {
    if (!guardWebPermission('cloudBackup')) return;
    const confirmed = window.confirm('Restore the latest cloud backup? Current local records will be replaced.');
    if (!confirmed) return;
    try {
      const result = await cloudRequest('api/v1/backup/latest');
      const backup = result.backup;
      if (!backup || typeof backup !== 'object') throw new Error('No cloud backup is available yet.');
      applyCloudBackup(backup);
      saveState();
      renderRouters(); renderHotspotUsers(); renderUserProfiles(); renderSessions(); renderVouchers(); renderSummary();
      showToast('Latest cloud backup restored.', 'success');
    } catch (error) {
      updateSyncIndicator(false);
      showToast(error.message, 'error');
    }
  });

  signOutButton?.addEventListener('click', () => {
    localStorage.removeItem('wirespot_web_session');
    localStorage.removeItem('wirespot_web_account');
    updateAccountHeader({ organization: 'WireSpot Operator', email: 'Not signed in' });
    updateSyncIndicator(false);
    authModal?.classList.remove('active');
    openAuth(false);
    showToast('You have been signed out.', 'info');
  });

  const btnRetrySync = document.getElementById('btn-retry-failed-sync');
  if (btnRetrySync) {
    btnRetrySync.addEventListener('click', () => {
      const failed = state.cloudQueue.filter(q => q.status === 'failed');
      if (!failed.length) {
        showToast('There are no failed sync operations to retry.', 'info');
        return;
      }
      failed.forEach(q => { q.status = 'pending'; });
      saveState();
      renderCloudQueue();
      renderWorkspaceOperations();
      renderSummary();
      showToast(`Queued ${failed.length} failed operation${failed.length === 1 ? '' : 's'} for retry.`, 'success');
    });
  }

  const btnClearSync = document.getElementById('btn-clear-completed-sync');
  if (btnClearSync) {
    btnClearSync.addEventListener('click', () => {
      state.cloudQueue = state.cloudQueue.filter(q => q.status !== 'completed');
      saveState();
      renderCloudQueue();
      showToast('Cleared completed sync operations from queue.', 'info');
    });
  }

  // ─── Add Router Handler ───
  const btnAddRouter = document.getElementById('btn-add-router');
  if (btnAddRouter) {
    btnAddRouter.addEventListener('click', () => {
      if (!guardWebPermission('routerManagement')) return;
      document.getElementById('modal-wizard')?.classList.add('active');
      showWizardStep(2);
    });
  }

  document.getElementById('btn-refresh-sessions')?.addEventListener('click', () => {
    if (!guardWebPermission('disconnectSessions')) return;
    renderSessions();
    showToast('Live session list refreshed.', 'info');
  });


  document.getElementById('btn-add-hotspot-user')?.addEventListener('click', async () => {
    if (!guardWebPermission('routerManagement')) return;
    const router = state.routers.find(item => item.status === 'online' || item.status === 'configured');
    const cloud = readCloudConfig?.();
    if (!router || !cloud?.url || !cloud.token) {
      showToast('Connect a router and WireSpot Cloud before provisioning a hotspot user.', 'error');
      return;
    }
    const username = prompt('Username:', `guest_${Date.now().toString().slice(-4)}`)?.trim();
    if (!username) return;
    const profile = prompt('Profile:', state.userProfiles[0]?.name || 'Guest')?.trim() || 'Guest';
    try {
      const result = await cloudRequest('api/v1/commands/pending', {
        method: 'POST',
        body: JSON.stringify({
          targetResourceId: router.id || router.ip,
          type: 'router_command',
          params: { command: '/ip/hotspot/user/add', host: router.ip, port: router.port, attributes: { name: username, profile } }
        })
      });
      state.hotspotUsers.push({ username, profile, uptimeLimit: 'Unlimited', dataLimit: 'Unlimited', bytesIn: '0 B', bytesOut: '0 B', syncStatus: 'queued', commandId: result.id });
      state.events.unshift({ time: new Date().toTimeString().substring(0, 8), source: 'CommandQueue', desc: `Hotspot user ${username} queued for ${router.name}`, status: 'info' });
      saveState(); renderHotspotUsers(); renderEvents(); renderSummary();
      showToast(`Hotspot user ${username} queued for ${router.name}.`, 'info');
    } catch (error) {
      showToast(`User was not queued: ${error.message}`, 'error');
    }
  });

  document.getElementById('btn-add-user-profile')?.addEventListener('click', async () => {
    if (!guardWebPermission('routerManagement')) return;
    const router = state.routers.find(item => item.status === 'online' || item.status === 'configured');
    const cloud = readCloudConfig?.();
    if (!router || !cloud?.url || !cloud.token) {
      showToast('Connect a router and WireSpot Cloud before provisioning a profile.', 'error');
      return;
    }
    const name = prompt('Profile name:', `Guest-${state.userProfiles.length + 1}`)?.trim();
    if (!name) return;
    try {
      const result = await cloudRequest('api/v1/commands/pending', {
        method: 'POST',
        body: JSON.stringify({
          targetResourceId: router.id || router.ip,
          type: 'router_command',
          params: { command: '/ip/hotspot/user/profile/add', host: router.ip, port: router.port, attributes: { name } }
        })
      });
      state.userProfiles.push({ name, downSpeed: '5 Mbps', upSpeed: '2 Mbps', sharedUsers: 1, timeout: '60m', syncStatus: 'queued', commandId: result.id });
      saveState(); renderUserProfiles();
      showToast(`Profile ${name} queued for ${router.name}.`, 'info');
    } catch (error) {
      showToast(`Profile was not queued: ${error.message}`, 'error');
    }
  });

  document.getElementById('btn-send-cli')?.addEventListener('click', async () => {
    if (!guardWebPermission('commandExecution')) return;
    const input = document.getElementById('cli-command-input');
    const output = document.getElementById('cli-output-text');
    const command = input?.value.trim();
    if (!command || !output) return;
    const selectedName = document.getElementById('cli-router-name')?.textContent?.replace(/^Connected to /, '').trim();
    const router = state.routers.find(item => item.name === selectedName);
    if (!router) {
      showToast('Select a connected router before sending a command.', 'error');
      return;
    }
    try {
      const result = await cloudRequest('api/v1/commands/pending', {
        method: 'POST',
        body: JSON.stringify({ targetResourceId: router.id || router.ip, type: 'router_command', params: { command, host: router.ip, port: router.port } })
      });
      output.textContent += `\n[operator] > ${command}\nQueued as ${result.id}; awaiting mobile agent.`;
      input.value = '';
      output.parentElement?.scrollTo(0, output.parentElement.scrollHeight);
      showToast('Command queued for the selected router.', 'success');
    } catch (error) {
      showToast(`Command was not queued: ${error.message}`, 'error');
    }
  });

  const planTitles = {
    trial: '7-day trial',
    smallMonthly: 'Small monthly',
    proMonthly: 'Pro monthly',
    proYearly: 'Pro yearly',
    lifetimeDevice: 'Lifetime device'
  };
  document.querySelectorAll('.plan-action').forEach(button => {
    button.addEventListener('click', () => {
      const title = planTitles[button.dataset.plan] || 'selected plan';
      document.querySelector('[data-tab="tab-cloud"]')?.click();
      showToast(`${title} selected. Complete activation or billing from the Cloud Sync tab.`, 'info');
    });
  });

  // ─── Refresh Button ───
  const btnRefresh = document.getElementById('btn-refresh');
  if (btnRefresh) {
    btnRefresh.addEventListener('click', async () => {
      const config = readCloudConfig?.();
      let refreshMessage = 'Dashboard data refreshed locally.';
      if (config?.url && config.token) {
        btnRefresh.disabled = true;
        try {
          const [routers, backup, telemetry] = await Promise.all([
            cloudRequest('api/v1/routers'),
            cloudRequest('api/v1/backup/latest').catch(() => null),
            cloudRequest('api/v1/telemetry?limit=120').catch(() => null)
          ]);
          if (Array.isArray(routers?.routers)) state.routers = routers.routers;
          if (backup?.backup && typeof backup.backup === 'object') applyCloudBackup(backup.backup);
          if (Array.isArray(telemetry?.telemetry)) state.telemetry = telemetry.telemetry;
          reconcileRoutersFromTelemetry();
          saveState();
          refreshMessage = 'Dashboard refreshed from WireSpot Cloud.';
        } catch (error) {
          refreshMessage = `Cloud refresh failed: ${error.message}`;
        } finally {
          btnRefresh.disabled = false;
        }
      }
      renderEvents();
      renderRouters();
      renderSessions();
      renderVouchers();
      renderHotspotUsers();
      renderWorkspaceOperations();
      renderSummary();
      applyWebPermissions();
      showToast(refreshMessage, refreshMessage.includes('failed') ? 'error' : 'info');
    });
  }

  // ─── Reports and real file exports ───
  const downloadFile = (filename, content, mimeType) => {
    const blob = new Blob([content], { type: mimeType });
    const link = document.createElement('a');
    link.href = URL.createObjectURL(blob);
    link.download = filename;
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(link.href), 0);
  };

  const csvCell = value => `"${String(value ?? '').replace(/"/g, '""')}"`;
  const toCsv = rows => rows.map(row => row.map(csvCell).join(',')).join('\r\n');
  const reportPeriod = () => {
    const range = document.getElementById('report-range')?.value || '30d';
    if (range === 'today') return { label: 'Today', from: new Date(new Date().setHours(0, 0, 0, 0)) };
    if (range === '7d') return { label: 'Last 7 days', from: new Date(Date.now() - 7 * 86400000) };
    if (range === 'ytd') return { label: 'Year to date', from: new Date(new Date().getFullYear(), 0, 1) };
    return { label: 'Last 30 days', from: new Date(Date.now() - 30 * 86400000) };
  };

  const reportRows = () => {
    const period = reportPeriod();
    return salesRecords().filter(sale => {
      const soldAt = saleDate(sale);
      return Number.isNaN(soldAt.getTime()) || soldAt >= period.from;
    });
  };

  const reportCurrency = document.getElementById('report-currency');
  const savedCurrency = localStorage.getItem('wirespot_currency') || 'NGN';
  const renderInvoiceAmounts = () => document.querySelectorAll('.invoice-amount').forEach(cell => {
    cell.textContent = formatMoney(cell.dataset.amount);
  });
  renderInvoiceAmounts();
  if (reportCurrency) reportCurrency.value = ['NGN', 'KES', 'GHS', 'USD'].includes(savedCurrency) ? savedCurrency : 'NGN';
  reportCurrency?.addEventListener('change', event => {
    localStorage.setItem('wirespot_currency', event.target.value);
    renderReport(); renderSummary(); renderVouchers(); renderInvoiceAmounts();
  });

  const renderReport = () => {
    const rows = reportRows();
    const period = reportPeriod();
    const revenue = rows.reduce((sum, sale) => sum + saleAmount(sale), 0);
    const summary = document.getElementById('report-summary');
    if (summary) summary.innerHTML = `
      <div class="report-metric"><span class="metric-label">Revenue</span><strong>${formatMoney(revenue)}</strong><small>${period.label}</small></div>
      <div class="report-metric"><span class="metric-label">Transactions</span><strong>${rows.length}</strong><small>Completed sales in period</small></div>
      <div class="report-metric"><span class="metric-label">Average sale</span><strong>${formatMoney(rows.length ? revenue / rows.length : 0)}</strong><small>Per transaction</small></div>
      <div class="report-metric"><span class="metric-label">Unrecorded stock</span><strong>${state.vouchers.filter(v => !v.soldAt && !['sold', 'paid', 'completed'].includes(String(v.status || '').toLowerCase())).length}</strong><small>Excluded from revenue</small></div>`;
    const label = document.getElementById('report-period-label');
    if (label) label.textContent = `${period.label} · ${rows.length} voucher${rows.length === 1 ? '' : 's'}`;
    const count = document.getElementById('report-row-count');
    if (count) count.textContent = `${rows.length} record${rows.length === 1 ? '' : 's'}`;
    const tbody = document.getElementById('report-table-body');
    if (tbody) tbody.innerHTML = rows.length ? rows.map(v => `
      <tr><td><code>${v.voucherId || v.id || '—'}</code></td><td>${v.paymentMethod || '—'}</td><td>${v.soldAt || '—'}</td>
      <td><span class="badge badge-success">completed</span></td><td>${formatMoney(saleAmount(v))}</td></tr>`).join('') : emptyRow(5, 'No completed sales in this period. Generated vouchers are excluded until sold.');
    return { rows, period, revenue };
  };

  document.getElementById('report-range')?.addEventListener('change', renderReport);
  document.getElementById('btn-export-excel')?.addEventListener('click', () => {
    if (!guardWebPermission('financialReports')) return;
    const { rows, period } = renderReport();
    const csv = toCsv([['Voucher/transaction', 'Payment method', 'Sold at', 'Status', `Amount (${reportCurrency?.value || 'NGN'})`], ...rows.map(v => [v.voucherId || v.id, v.paymentMethod || '', v.soldAt || '', 'completed', saleAmount(v).toFixed(2)])]);
    downloadFile(`wirespot-report-${period.label.toLowerCase().replaceAll(' ', '-')}.csv`, csv, 'text/csv;charset=utf-8');
    showToast('CSV report downloaded. It opens directly in Excel.', 'success');
  });
  document.getElementById('btn-export-json')?.addEventListener('click', () => {
    if (!guardWebPermission('financialReports')) return;
    const snapshot = { version: 1, exportedAt: new Date().toISOString(), ...state };
    downloadFile(`wirespot-workspace-${new Date().toISOString().slice(0, 10)}.json`, JSON.stringify(snapshot, null, 2), 'application/json');
    showToast('Workspace JSON backup downloaded.', 'success');
  });
  const printReport = (title, rows) => {
    const popup = window.open('', '_blank', 'width=960,height=720');
    if (!popup) { showToast('Allow pop-ups to print this report.', 'error'); return; }
    const period = reportPeriod();
    const body = rows.map(v => `<tr><td>${v.voucherId || v.id || '—'}</td><td>${v.paymentMethod || '—'}</td><td>${v.soldAt || '—'}</td><td>completed</td><td>${formatMoney(saleAmount(v))}</td></tr>`).join('');
    popup.document.write(`<!doctype html><html><head><title>${title}</title><style>body{font:14px Arial;color:#172033;padding:36px}header{display:flex;align-items:center;gap:14px;border-bottom:2px solid #0b8fff;padding-bottom:16px}header img{width:48px;height:48px;border-radius:12px}h1{margin:0;font-size:24px}small{color:#64748b}table{width:100%;border-collapse:collapse;margin-top:28px}th,td{padding:10px;border-bottom:1px solid #dbe3ef;text-align:left}th{background:#eef6ff}.total{margin-top:24px;text-align:right;font-size:18px;font-weight:bold}@media print{button{display:none}}</style></head><body><header><img src="${location.origin}/wirespot_mark.jpg"><div><h1>${title}</h1><small>${period.label} · Generated ${new Date().toLocaleString()}</small></div></header><table><thead><tr><th>Transaction</th><th>Payment method</th><th>Sold at</th><th>Status</th><th>Amount</th></tr></thead><tbody>${body || '<tr><td colspan="5">No records in this period.</td></tr>'}</tbody></table><div class="total">Total revenue: ${formatMoney(rows.reduce((sum, sale) => sum + saleAmount(sale), 0))}</div><script>window.onload=()=>{window.print();}</script></body></html>`);
    popup.document.close();
  };
  document.getElementById('btn-export-pdf')?.addEventListener('click', () => {
    if (!guardWebPermission('financialReports')) return;
    const { rows } = renderReport();
    printReport('WireSpot Sales Report', rows);
  });
  renderReport();

  // ─── Thermal Receipt Live Preview Sync ───
  const tpHeader = document.getElementById('tp-header');
  const tpFooter = document.getElementById('tp-footer');

  if (tpHeader) {
    tpHeader.addEventListener('input', (e) => {
      document.getElementById('prev-tp-header').textContent = e.target.value || 'HOTSPOT PASS';
    });
  }
  if (tpFooter) {
    tpFooter.addEventListener('input', (e) => {
      document.getElementById('prev-tp-footer').textContent = e.target.value || '';
    });
  }

  const btnPrintSample = document.getElementById('btn-print-sample');
  if (btnPrintSample) {
    btnPrintSample.addEventListener('click', () => {
      window.print();
    });
  }

  // ─── Chart.js Setup ───
  const initCharts = () => {
    const salesCtx = document.getElementById('salesChart');
    if (salesCtx && typeof Chart !== 'undefined') {
      const report = renderReport();
      const days = Array.from({ length: 7 }, (_, index) => {
        const date = new Date(Date.now() - (6 - index) * 86400000);
        return { date, label: date.toLocaleDateString(undefined, { weekday: 'short' }), total: 0 };
      });
      report.rows.forEach(sale => {
        const soldAt = saleDate(sale);
        const day = days.find(item => soldAt.toDateString() === item.date.toDateString());
        if (day) day.total += saleAmount(sale);
      });
      new Chart(salesCtx, {
        type: 'line',
        data: { labels: days.map(day => day.label), datasets: [{ label: `Revenue (${currentCurrency()})`, data: days.map(day => day.total), borderColor: '#18bfff', backgroundColor: 'rgba(24,191,255,.12)', fill: true, tension: .35 }] },
        options: { responsive: true, plugins: { legend: { labels: { color: '#94a3b8' } } }, scales: { x: { grid: { color: 'rgba(255,255,255,.05)' }, ticks: { color: '#64748b' } }, y: { beginAtZero: true, grid: { color: 'rgba(255,255,255,.05)' }, ticks: { color: '#64748b' } } } }
      });
    }
    const bwCtx = document.getElementById('bandwidthChart');
    if (bwCtx && typeof Chart !== 'undefined') {
      const telemetry = Array.isArray(state.telemetry) ? state.telemetry.slice(-7) : [];
      const telemetryRows = telemetry.length ? telemetry : [{ downloadMbps: 0, uploadMbps: 0 }];
      new Chart(bwCtx, {
        type: 'line',
        data: {
          labels: telemetry.length
            ? telemetry.map(point => point.time || new Date(point.recordedAt || Date.now()).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' }))
            : ['No telemetry'],
          datasets: [
            {
              label: 'Download (Mbps)',
              data: telemetryRows.map(point => Number(point.downloadMbps) || 0),
              borderColor: '#38bdf8',
              backgroundColor: 'rgba(56, 189, 248, 0.1)',
              fill: true,
              tension: 0.4
            },
            {
              label: 'Upload (Mbps)',
              data: telemetryRows.map(point => Number(point.uploadMbps) || 0),
              borderColor: '#818cf8',
              backgroundColor: 'rgba(129, 140, 248, 0.1)',
              fill: true,
              tension: 0.4
            }
          ]
        },
        options: {
          responsive: true,
          plugins: { legend: { labels: { color: '#94a3b8' } } },
          scales: {
            x: { grid: { color: 'rgba(255,255,255,0.05)' }, ticks: { color: '#64748b' } },
            y: { grid: { color: 'rgba(255,255,255,0.05)' }, ticks: { color: '#64748b' } }
          }
        }
      });
    }

    const cpuCtx = document.getElementById('cpuChart');
    if (cpuCtx && typeof Chart !== 'undefined') {
      const routersWithCpu = state.routers.filter(router => Number.isFinite(Number(router.cpuLoad)));
      new Chart(cpuCtx, {
        type: 'bar',
        data: {
          labels: routersWithCpu.length ? routersWithCpu.map(router => router.name) : ['No router telemetry'],
          datasets: [{
            label: 'CPU Load %',
            data: routersWithCpu.length ? routersWithCpu.map(router => Number(router.cpuLoad) || 0) : [0],
            backgroundColor: [
              'rgba(56, 189, 248, 0.7)',
              'rgba(52, 211, 153, 0.7)',
              'rgba(129, 140, 248, 0.7)',
              'rgba(251, 191, 36, 0.7)',
              'rgba(251, 113, 133, 0.7)',
              'rgba(167, 139, 250, 0.7)'
            ],
            borderRadius: 6
          }]
        },
        options: {
          responsive: true,
          plugins: { legend: { display: false } },
          scales: {
            x: { grid: { display: false }, ticks: { color: '#64748b' } },
            y: { grid: { color: 'rgba(255,255,255,0.05)' }, ticks: { color: '#64748b' }, max: 100 }
          }
        }
      });
    }
  };

  initCharts();
});
