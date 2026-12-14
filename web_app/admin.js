(() => {
  const $ = id => document.getElementById(id);
  const auth = $('admin-auth'), dashboard = $('admin-dashboard');
  const error = message => { $('admin-error').textContent = message || ''; };
  const render = payload => {
    $('admin-active').textContent = payload.activeCount ?? 0;
    $('admin-total').textContent = payload.totalCount ?? 0;
    $('admin-orgs').textContent = payload.organizations ?? 0;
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
  };
  const load = async () => {
    const base = $('admin-api').value.trim().replace(/\/$/, '');
    const token = sessionStorage.getItem('wirespot_platform_admin_session');
    const response = await fetch(`${base}/api/v1/admin/clients`, { headers: { Authorization: `Bearer ${token}` } });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(payload.error || `Request failed (${response.status})`);
    render(payload);
  };
  $('admin-connect').addEventListener('click', async () => {
    const base = $('admin-api').value.trim().replace(/\/$/, '');
    const email = $('admin-email').value.trim();
    const password = $('admin-password').value;
    const token = $('admin-token').value.trim();
    if ((!email || !password) && !token) return error('Enter the administrator email/password or platform token.');
    try {
      if (token) {
        // A configured platform token is already the admin credential; use it
        // directly so token-based deployments do not depend on the login
        // exchange route being rolled out at the same time as hosting.
        sessionStorage.setItem('wirespot_platform_admin_session', token);
        await load(); auth.hidden = true; dashboard.hidden = false; error('');
        return;
      }
      const response = await fetch(`${base}/api/v1/admin/auth/login`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(token ? { token } : { email, password }) });
      const payload = await response.json().catch(() => ({}));
      if (!response.ok || !payload.accessToken) throw new Error(payload.error || 'Administrator sign-in failed.');
      sessionStorage.setItem('wirespot_platform_admin_session', payload.accessToken);
      await load(); auth.hidden = true; dashboard.hidden = false; error('');
    } catch (e) { sessionStorage.removeItem('wirespot_platform_admin_session'); error(e.message); }
  });
  $('admin-refresh').addEventListener('click', () => load().catch(e => error(e.message)));
})();
