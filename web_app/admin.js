(() => {
  const $ = id => document.getElementById(id);
  const auth = $('admin-auth'), dashboard = $('admin-dashboard');
  const error = message => { $('admin-error').textContent = message || ''; };
  const render = payload => {
    $('admin-active').textContent = payload.activeCount ?? 0;
    $('admin-total').textContent = payload.totalCount ?? 0;
    $('admin-orgs').textContent = payload.organizations ?? 0;
    $('admin-users').textContent = Array.isArray(payload.users) ? payload.users.length : 0;
    const rows = Array.isArray(payload.clients) ? payload.clients : [];
    $('admin-clients').innerHTML = rows.length ? rows.map(client => {
      const seen = new Date(client.lastSeenAt || '');
      const date = Number.isNaN(seen.getTime()) ? '—' : seen.toLocaleString([], { dateStyle: 'medium', timeStyle: 'short' });
      return `<tr><td><code>${client.organizationId || '—'}</code></td><td><strong>${client.deviceLabel || 'WireSpot installation'}</strong><br><code>${String(client.clientId || '').slice(0, 12)}…</code></td><td>${client.platform || 'unknown'}</td><td>${client.appVersion || 'unknown'}</td><td>${client.region || 'Not provided'}</td><td>${date}</td><td><span class="badge badge-${client.active ? 'success' : 'info'}">${client.active ? 'Active' : 'Inactive'}</span></td><td><button class="btn btn-danger btn-revoke-client" data-org="${client.organizationId}" data-client="${client.clientId}">Remove</button></td></tr>`;
    }).join('') : '<tr><td colspan="8">No client heartbeats received yet.</td></tr>';
    document.querySelectorAll('.btn-revoke-client').forEach(button => button.addEventListener('click', async () => {
      if (!confirm('Remove this installation from the platform inventory?')) return;
      const base = $('admin-api').value.trim().replace(/\/$/, '');
      const response = await fetch(`${base}/api/v1/admin/clients?organizationId=${encodeURIComponent(button.dataset.org)}&clientId=${encodeURIComponent(button.dataset.client)}`, { method: 'DELETE', headers: { Authorization: `Bearer ${sessionStorage.getItem('wirespot_platform_admin_session')}` } });
      if (!response.ok) throw new Error('The installation could not be removed.');
      await load();
    }));
    const users = Array.isArray(payload.users) ? payload.users : [];
    const sessions = Array.isArray(payload.sessions) ? payload.sessions : [];
    $('admin-users-table').innerHTML = users.length ? users.map(user => {
      const session = sessions.find(item => item.organizationId === user.organizationId && item.active);
      return `<tr><td>${user.email || '—'}</td><td><code>${user.organizationId || '—'}</code></td><td>${user.role || '—'}</td><td><span class="badge badge-${session ? 'success' : 'info'}">${session ? 'Active session' : 'No active session'}</span></td></tr>`;
    }).join('') : '<tr><td colspan="4">No users registered.</td></tr>';
    const bindings = Array.isArray(payload.bindings) ? payload.bindings : [];
    const queues = Array.isArray(payload.queues) ? payload.queues : [];
    $('admin-ops-table').innerHTML = [...bindings.map(item => ({ ...item, kind: 'Pairing binding', state: item.active ? 'Active' : 'Expired', time: item.expiresAt })), ...queues.map(item => ({ ...item, kind: `Queue: ${item.type || 'command'}`, state: item.status || 'pending', time: item.createdAt }))].map(item => `<tr><td>${item.kind}</td><td><code>${item.organizationId || '—'}</code></td><td>${item.state}</td><td>${item.time || '—'}</td></tr>`).join('') || '<tr><td colspan="4">No bindings or queued commands.</td></tr>';
    const deployment = payload.deployment || {};
    const cookies = payload.cookies || {};
    $('admin-deployment').innerHTML = `<div><strong>API mode</strong><span>${deployment.authenticationMode || 'unknown'}</span></div><div><strong>Production ready</strong><span>${deployment.productionReady ? 'Yes' : 'No'}</span></div><div><strong>Cookies</strong><span>${cookies.storedByApi ? 'Stored by API' : 'Not stored by API'}</span></div><div><strong>Configuration</strong><span>${(deployment.configurationGaps || []).join(', ') || 'Complete'}</span></div>`;
  };
  const load = async () => {
    const base = $('admin-api').value.trim().replace(/\/$/, '');
    const token = sessionStorage.getItem('wirespot_platform_admin_session');
    const response = await fetch(`${base}/api/v1/admin/overview`, { headers: { Authorization: `Bearer ${token}` } });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(payload.error || `Request failed (${response.status})`);
    render(payload);
  };
  $('admin-connect').addEventListener('click', async () => {
    const base = $('admin-api').value.trim().replace(/\/$/, '');
    const token = $('admin-token').value.trim();
    if (!token) return error('Enter the platform-admin token.');
    try {
      if (token) {
        // A configured platform token is already the admin credential; use it
        // directly so token-based deployments do not depend on the login
        // exchange route being rolled out at the same time as hosting.
        sessionStorage.setItem('wirespot_platform_admin_session', token);
        await load(); auth.hidden = true; dashboard.hidden = false; error('');
        return;
      }
      sessionStorage.setItem('wirespot_platform_admin_session', token);
      await load(); auth.hidden = true; dashboard.hidden = false; error('');
    } catch (e) { sessionStorage.removeItem('wirespot_platform_admin_session'); error(e.message); }
  });
  $('admin-refresh').addEventListener('click', () => load().catch(e => error(e.message)));
})();
