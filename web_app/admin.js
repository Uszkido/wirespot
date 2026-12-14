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
      return `<tr><td><code>${client.organizationId || '—'}</code></td><td><strong>${client.deviceLabel || 'WireSpot installation'}</strong><br><code>${String(client.clientId || '').slice(0, 12)}…</code></td><td>${client.platform || 'unknown'}</td><td>${client.appVersion || 'unknown'}</td><td>${client.region || 'Not provided'}</td><td>${date}</td><td><span class="badge badge-${client.active ? 'success' : 'info'}">${client.active ? 'Active' : 'Inactive'}</span></td></tr>`;
    }).join('') : '<tr><td colspan="7">No client heartbeats received yet.</td></tr>';
  };
  const load = async () => {
    const base = $('admin-api').value.trim().replace(/\/$/, '');
    const token = sessionStorage.getItem('wirespot_platform_admin_token');
    const response = await fetch(`${base}/api/v1/admin/clients`, { headers: { Authorization: `Bearer ${token}` } });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok) throw new Error(payload.error || `Request failed (${response.status})`);
    render(payload);
  };
  $('admin-connect').addEventListener('click', async () => {
    const token = $('admin-token').value.trim(); if (!token) return error('Enter the platform-admin token.');
    sessionStorage.setItem('wirespot_platform_admin_token', token);
    try { await load(); auth.hidden = true; dashboard.hidden = false; error(''); } catch (e) { sessionStorage.removeItem('wirespot_platform_admin_token'); error(e.message); }
  });
  $('admin-refresh').addEventListener('click', () => load().catch(e => error(e.message)));
})();
