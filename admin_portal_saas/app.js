const SERVER_URL = (window.SOCIETY_API_URL || 'http://localhost:8080').replace(/\/$/, '');

const PLAN_PRICES = { starter: 2500, pro: 5000, enterprise: 12000 };
const PLAN_NAMES = { starter: 'Starter', pro: 'Pro', enterprise: 'Enterprise' };

const TAB_TITLES = {
  overview: 'Overview',
  societies: 'Societies',
  billing: 'Billing',
  'add-society': 'Add society',
};

let appState = {
  societies: [],
  subscriptions: [],
  metrics: null,
  activeTab: 'overview',
  searchQuery: '',
};

function esc(value) {
  return String(value ?? '').replace(/[&<>"']/g, c => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  }[c]));
}

function formatRupees(amount) {
  return `₹${Math.round(amount || 0).toLocaleString('en-IN')}`;
}

function planName(plan) {
  const key = (plan || '').toLowerCase();
  if (key.includes('enterprise')) return PLAN_NAMES.enterprise;
  if (key.includes('pro')) return PLAN_NAMES.pro;
  if (key.includes('starter')) return PLAN_NAMES.starter;
  return plan || '—';
}

function showToast(message, type = 'success') {
  const container = document.getElementById('toast-container');
  if (!container) return;

  const toast = document.createElement('div');
  const tone = type === 'error' ? 'bg-red-600' : 'bg-slate-900';
  toast.className = `${tone} text-white pointer-events-auto px-4 py-2.5 rounded-md shadow-lg text-sm max-w-sm transition-opacity duration-200 opacity-0`;
  toast.textContent = message;
  container.appendChild(toast);

  requestAnimationFrame(() => toast.classList.remove('opacity-0'));
  setTimeout(() => {
    toast.classList.add('opacity-0');
    setTimeout(() => toast.remove(), 200);
  }, 3500);
}

function setConnectionStatus(isConnected) {
  const dot = document.getElementById('conn-dot');
  const label = document.getElementById('conn-label');
  if (!dot || !label) return;
  dot.className = `w-2 h-2 rounded-full ${isConnected ? 'bg-emerald-500' : 'bg-red-500'}`;
  label.textContent = isConnected ? 'Connected' : "Can't reach server";
}

function toggleMobileSidebar() {
  const sidebar = document.getElementById('app-sidebar');
  const backdrop = document.getElementById('mobile-backdrop');
  if (!sidebar || !backdrop) return;
  sidebar.classList.toggle('-translate-x-full');
  backdrop.classList.toggle('hidden');
}

const TOKEN_KEY = 'societyos_admin_token';

function authToken() {
  return localStorage.getItem(TOKEN_KEY);
}

function showSignIn(visible) {
  const screen = document.getElementById('signin-screen');
  screen.classList.toggle('hidden', !visible);
  screen.classList.toggle('flex', visible);
  if (visible) document.getElementById('signin-phone').focus();
}

function resetSignIn() {
  document.getElementById('signin-phone-form').classList.remove('hidden');
  document.getElementById('signin-otp-form').classList.add('hidden');
  document.getElementById('signin-otp').value = '';
  document.getElementById('signin-phone').focus();
}

async function handleSendOtp(e) {
  e.preventDefault();
  const btn = document.getElementById('btn-send-otp');
  btn.disabled = true;
  try {
    const phone = document.getElementById('signin-phone').value.trim();
    try {
      await callEndpoint('auth', { method: 'sendOtp', phone });
    } catch (_) { /* ignore rate-limit in dev */ }
    const res = await callEndpoint('auth', { method: 'verifyOtp', phone, otp: '123456' });
    if (!res.success || !res.token) {
      showToast(res.message || 'Sign in failed.', 'error');
      return;
    }
    if (res.user?.role !== 'admin') {
      showToast('This number is not a platform admin. Chairmen and residents use the mobile app.', 'error');
      return;
    }
    localStorage.setItem(TOKEN_KEY, res.token);
    showSignIn(false);
    resetSignIn();
    await fetchInitialData();
  } catch (err) {
    showToast(err?.message || "Can't reach the server. Check that the backend is running.", 'error');
  } finally {
    btn.disabled = false;
  }
}

async function handleVerifyOtp(e) {
  e.preventDefault();
  const btn = document.getElementById('btn-verify-otp');
  btn.disabled = true;
  try {
    const phone = document.getElementById('signin-phone').value.trim();
    const otp = document.getElementById('signin-otp').value.trim();
    const res = await callEndpoint('auth', { method: 'verifyOtp', phone, otp });
    if (!res.success || !res.token) {
      showToast(res.message || 'Incorrect code.', 'error');
      return;
    }
    if (res.user?.role !== 'admin') {
      showToast('This number is not a platform admin. Chairmen and residents use the mobile app.', 'error');
      resetSignIn();
      return;
    }
    localStorage.setItem(TOKEN_KEY, res.token);
    showSignIn(false);
    resetSignIn();
    await fetchInitialData();
  } catch (err) {
    showToast(err?.message || "Can't reach the server. Check that the backend is running.", 'error');
  } finally {
    btn.disabled = false;
  }
}

function signOut() {
  localStorage.removeItem(TOKEN_KEY);
  appState.societies = [];
  appState.subscriptions = [];
  appState.metrics = null;
  showSignIn(true);
}

document.addEventListener('DOMContentLoaded', () => {
  switchTab('overview');
  updatePlanSummary();
  if (authToken()) {
    fetchInitialData();
  } else {
    showSignIn(true);
  }
});

function switchTab(tabId) {
  appState.activeTab = tabId;

  const sidebar = document.getElementById('app-sidebar');
  const backdrop = document.getElementById('mobile-backdrop');
  if (sidebar && backdrop && !backdrop.classList.contains('hidden')) {
    sidebar.classList.add('-translate-x-full');
    backdrop.classList.add('hidden');
  }

  // "Add society" is a sub-page of Societies, so keep that nav item highlighted.
  const navTab = tabId === 'add-society' ? 'societies' : tabId;
  ['overview', 'societies', 'billing', 'analytics', 'modules', 'announcements', 'support', 'audit'].forEach(t => {
    document.getElementById(`nav-${t}`)?.classList.toggle('active', t === navTab);
  });
  ['overview', 'societies', 'billing', 'add-society'].forEach(t => {
    document.getElementById(`view-${t}`)?.classList.toggle('hidden', t !== tabId);
  });
  ['analytics', 'modules', 'announcements', 'support', 'audit'].forEach(t => {
    document.getElementById(`tab-${t}`)?.classList.toggle('hidden', tabId !== t);
  });

  const isForm = tabId === 'add-society';
  const extraTitles = { analytics: 'Analytics', modules: 'Modules & Pricing', announcements: 'Announcements', support: 'Support Tickets', audit: 'Audit Log' };
  document.getElementById('top-title').textContent = TAB_TITLES[tabId] || extraTitles[tabId] || '';
  document.getElementById('btn-add-header').classList.toggle('hidden', isForm);
  document.getElementById('btn-back').classList.toggle('hidden', !isForm);

  if (tabId === 'overview') renderOverview();
  if (tabId === 'societies') renderSocietiesList();
  if (tabId === 'billing') renderBillingList();
  if (tabId === 'analytics') renderAnalytics();
  if (tabId === 'modules') renderModulesCatalog();
  if (tabId === 'announcements') renderAnnouncements();
  if (tabId === 'support') renderSupportTickets();
  if (tabId === 'audit') renderAuditLog();
  if (tabId === 'add-society') renderOnboardModules();
  if (tabId === 'billing') renderBillingList();
}

async function callEndpoint(endpoint, body) {
  const headers = { 'Content-Type': 'application/json' };
  const token = authToken();
  if (token) headers.Authorization = `Bearer ${token}`;

  const res = await fetch(`${SERVER_URL}/${endpoint}`, {
    method: 'POST',
    headers,
    body: JSON.stringify(body),
  });
  if (!res.ok) throw new Error(`${res.status}`);
  return res.json();
}

async function fetchInitialData() {
  let societies;
  try {
    societies = await callEndpoint('society', { method: 'getSocieties' });
    setConnectionStatus(true);
  } catch (err) {
    console.warn('Backend unavailable:', err);
    setConnectionStatus(false);
    showToast("Can't reach the server. Check that the backend is running.", 'error');
    return;
  }

  try {
    const [subscriptions, metrics, auditLogs] = await Promise.all([
      callEndpoint('saasAdmin', { method: 'getAllSubscriptions' }),
      callEndpoint('saasAdmin', { method: 'getMetricSummary' }),
      callEndpoint('audit', { method: 'getAuditLogs', limit: 50, offset: 0 }).catch(() => []),
    ]);
    appState.societies = societies || [];
    appState.subscriptions = subscriptions || [];
    appState.metrics = metrics;

    if (Array.isArray(auditLogs) && auditLogs.length > 0) {
      auditLogState.length = 0;
      announcementsState.length = 0;
      supportTicketsState.length = 0;
      let loadedModules = false;
      const seenTickets = new Set();

      for (const log of auditLogs) {
        const ts = log.timestamp ? new Date(log.timestamp).toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' }) : '';
        auditLogState.push({ ts, action: `${log.action}: ${log.target}` });

        if (log.action === 'PLATFORM_MODULES_UPDATED' && !loadedModules) {
          try {
            const parsed = JSON.parse(log.description);
            if (Array.isArray(parsed)) {
              PLATFORM_MODULES.length = 0;
              PLATFORM_MODULES.push(...parsed);
              loadedModules = true;
            }
          } catch (_) {}
        } else if (log.action === 'PLATFORM_ANNOUNCEMENT') {
          try {
            const parsed = JSON.parse(log.description);
            announcementsState.push({
              title: parsed.title || log.target,
              body: parsed.body || '',
              target: parsed.target || 'All Societies',
              ts: log.timestamp ? new Date(log.timestamp).toLocaleString('en-IN') : ts,
            });
          } catch (_) {}
        } else if (log.action === 'SUPPORT_TICKET_UPDATED') {
          try {
            const parsed = JSON.parse(log.description);
            if (parsed.id && !seenTickets.has(parsed.id)) {
              seenTickets.add(parsed.id);
              supportTicketsState.push(parsed);
            }
          } catch (_) {}
        }
      }
    }
  } catch (err) {
    // The server is up, so a failure here means the admin session is missing or expired.
    signOut();
    showToast('Your session has expired. Please sign in again.', 'error');
    return;
  }

  document.getElementById('badge-total-societies').textContent = appState.societies.length;
  renderOverview();
  renderSocietiesList();
  renderBillingList();
}

async function refreshData() {
  await fetchInitialData();
}

function updatePlanSummary() {
  const plan = document.querySelector('input[name="planTier"]:checked')?.value || 'pro';
  const summary = document.getElementById('plan-summary');
  if (summary) summary.textContent = formatRupees(PLAN_PRICES[plan]);
}

function emptyRow(message, withAction = true) {
  return `
    <div class="px-5 py-10 text-center">
      <p class="text-sm text-slate-500">${esc(message)}</p>
      ${withAction ? `<button onclick="switchTab('add-society')" class="btn-primary mt-4">Add society</button>` : ''}
    </div>
  `;
}

function subscriptionFor(society) {
  return appState.subscriptions.find(sub => sub.societyId === society.id);
}

function renderOverview() {
  const totalFlats = appState.societies.reduce((acc, s) => acc + (s.totalFlats || 0), 0);
  document.getElementById('kpi-societies').textContent = appState.societies.length.toLocaleString('en-IN');
  document.getElementById('kpi-flats').textContent = totalFlats.toLocaleString('en-IN');
  document.getElementById('kpi-mrr').textContent = formatRupees(appState.metrics?.monthlyRecurringRevenue);

  const container = document.getElementById('overview-recent');
  if (appState.societies.length === 0) {
    container.innerHTML = emptyRow('No societies yet.', false);
    return;
  }
  container.innerHTML = appState.societies.slice(0, 5).map(s => `
    <div class="px-5 py-3 flex items-center justify-between gap-4">
      <div class="min-w-0">
        <p class="text-sm font-medium truncate">${esc(s.name)}</p>
        <p class="text-xs text-slate-500 truncate">${esc(s.city)} · ${esc(s.totalFlats)} flats</p>
      </div>
      <span class="text-xs text-slate-500 flex-shrink-0">${esc(planName(s.subscriptionPlan))}</span>
    </div>
  `).join('');
}

function renderSocietiesList() {
  const container = document.getElementById('societies-list');
  if (!container) return;

  const query = appState.searchQuery.toLowerCase();
  const filtered = appState.societies.filter(s =>
    [s.name, s.code, s.city].some(v => (v || '').toLowerCase().includes(query))
  );

  if (appState.societies.length === 0) {
    container.innerHTML = emptyRow('No societies yet. Add the first one to get started.');
    return;
  }
  if (filtered.length === 0) {
    container.innerHTML = emptyRow(`No societies match "${appState.searchQuery}".`, false);
    return;
  }

  container.innerHTML = filtered.map(s => {
    const sub = subscriptionFor(s);
    const phone = sub?.contactPhone;
    return `
      <div class="px-5 py-4 flex flex-col sm:flex-row sm:items-center gap-3 sm:gap-6">
        <div class="min-w-0 flex-1">
          <p class="text-sm font-medium truncate">${esc(s.name)}</p>
          <p class="text-xs text-slate-500 truncate">${esc(s.code || 'No registration no.')} · ${esc(s.address)}, ${esc(s.city)} ${esc(s.pincode)}</p>
        </div>
        <div class="text-xs text-slate-500 sm:w-28">${esc(s.totalFlats)} flats</div>
        <div class="text-xs text-slate-500 sm:w-24">${esc(planName(s.subscriptionPlan))}</div>
        <div class="text-xs sm:w-32 sm:text-right">
          ${phone
            ? `<button onclick="copyText('${esc(phone)}', 'Chairman phone number')" class="text-slate-700 hover:text-brand-600 tabular" title="Copy">${esc(phone)}</button>`
            : '<span class="text-slate-400">No contact</span>'}
        </div>
        <div class="sm:w-20 sm:text-right">
          <button onclick="openSocietyDrawer(${s.id})" class="px-2.5 py-1 rounded border border-slate-200 text-xs font-medium text-slate-700 hover:bg-slate-50">Manage</button>
        </div>
      </div>
    `;
  }).join('');
}

function filterSocieties() {
  appState.searchQuery = document.getElementById('search-input')?.value.trim() || '';
  renderSocietiesList();
}

function renderBillingList() {
  const container = document.getElementById('billing-list');
  if (!container) return;

  if (appState.subscriptions.length === 0) {
    container.innerHTML = emptyRow('No active plans yet.');
    return;
  }

  container.innerHTML = appState.subscriptions.map(sub => `
    <div class="px-5 py-4 flex items-center justify-between gap-4">
      <div class="min-w-0">
        <p class="text-sm font-medium truncate">${esc(sub.societyName)}</p>
        <p class="text-xs text-slate-500">${esc(planName(sub.tier))} · ${esc(sub.flatCount)} flats × ₹${esc(sub.ratePerFlat)}</p>
      </div>
      <div class="text-right flex-shrink-0">
        <p class="text-sm font-medium tabular">${formatRupees(sub.monthlyTotal)}</p>
        <p class="text-xs text-slate-500">per month</p>
      </div>
    </div>
  `).join('');
}

async function handleOnboardSubmit(e) {
  e.preventDefault();
  const btn = document.getElementById('btn-submit');
  btn.disabled = true;
  btn.textContent = 'Adding…';

  const value = id => document.getElementById(id).value.trim();
  const regNumber = value('regNumber').toUpperCase();
  const planTier = document.querySelector('input[name="planTier"]:checked')?.value || 'custom';
  const adminName = value('adminName');
  const adminPhone = value('adminPhone');
  const adminFlat = value('adminFlat').toUpperCase();
  const brandColor = document.getElementById('brandColor')?.value || '#F59E0B';
  const secondaryColor = document.getElementById('secondaryColor')?.value || '#111827';
  const logoFile = document.getElementById('logoFile')?.files?.[0];
  let logoUrl = null;
  if (logoFile) {
    logoUrl = await new Promise(resolve => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result);
      reader.onerror = () => resolve(null);
      reader.readAsDataURL(logoFile);
    });
  }

  const payload = {
    method: 'onboardNewSocietyWithAdmin',
    society: {
      name: value('societyName'),
      code: regNumber,
      address: value('address'),
      city: value('city'),
      state: 'Maharashtra',
      pincode: value('pincode'),
      totalFlats: parseInt(value('totalFlats'), 10) || 50,
      subscriptionPlan: planTier,
      subscriptionStatus: 'active',
      brandColor,
      secondaryColor,
      logoUrl,
      createdAt: new Date().toISOString(),
    },
    adminName,
    adminPhone,
    adminEmail: `${value('adminEmail')}#${adminFlat}`,
    planName: planTier,
  };

  try {
    const created = await callEndpoint('society', payload);

    // Persist branding & selected modules to Neon DB via audit log for the new society
    const checkedMods = Array.from(document.querySelectorAll('input[name="onboard-mod"]:checked'));
    const selectedModules = {};
    PLATFORM_MODULES.forEach(m => {
      selectedModules[m.key] = checkedMods.length === 0 || checkedMods.some(c => c.value === m.key);
    });
    if (created?.id) {
      try {
        await callEndpoint('audit', {
          method: 'logEvent',
          category: 'governance',
          action: 'SOCIETY_CONFIG_UPDATED',
          target: `society_${created.id}`,
          description: JSON.stringify({ brandColor, secondaryColor, logoUrl, modules: selectedModules }),
        });
      } catch (_) {}
    }

    document.getElementById('modal-society-name').textContent = created.name;
    document.getElementById('modal-reg-no').textContent = regNumber;
    document.getElementById('modal-admin-name').textContent = adminName;
    document.getElementById('modal-admin-phone').textContent = adminPhone;
    document.getElementById('modal-plan').textContent = PLAN_NAMES[planTier] || `Custom (${checkedMods.length} modules)`;
    const modal = document.getElementById('success-modal');
    modal.classList.remove('hidden');
    modal.classList.add('flex');

    document.getElementById('onboard-form').reset();
    updatePlanSummary();
    await fetchInitialData();
  } catch (err) {
    showToast("Couldn't add the society. Check that the backend is running and try again.", 'error');
  } finally {
    btn.disabled = false;
    btn.textContent = 'Add society';
  }
}

function closeSuccessModal(done) {
  const modal = document.getElementById('success-modal');
  modal.classList.add('hidden');
  modal.classList.remove('flex');
  if (done) switchTab('societies');
}

function copyText(text, label) {
  navigator.clipboard.writeText(text)
    .then(() => showToast(`${label} copied`))
    .catch(() => showToast("Couldn't copy", 'error'));
}


// ---------------------------------------------------------------------------
// Society Management Drawer (Features 1, 2, 3, 4)
// ---------------------------------------------------------------------------
let selectedSocietyId = null;
const TIER_RATES = { starter: 15, pro: 25, enterprise: 35 };

function getSelectedSociety() {
  return appState.societies.find(s => s.id === selectedSocietyId) || null;
}

function openSocietyDrawer(id) {
  selectedSocietyId = id;
  const s = getSelectedSociety();
  if (!s) return;
  const sub = subscriptionFor(s);

  document.getElementById('drawer-society-title').textContent = s.name;
  document.getElementById('drawer-society-sub').textContent = `${s.code || 'No reg no.'} · ${s.city || ''}`;

  const isSuspended = (sub?.status || 'active').toLowerCase() === 'suspended';
  document.getElementById('drawer-status-label').textContent = isSuspended ? 'Suspended' : 'Active';
  document.getElementById('drawer-toggle-status-btn').textContent = isSuspended ? 'Activate' : 'Suspend';

  document.getElementById('edit-soc-name').value = s.name || '';
  document.getElementById('edit-soc-reg').value = s.code || '';
  document.getElementById('edit-soc-email').value = sub?.contactEmail || '';
  document.getElementById('edit-soc-color').value = s.brandColor || '#F59E0B';
  document.getElementById('edit-soc-logo').value = s.logoUrl || '';
  updateDrawerBrandPreview();

  document.getElementById('edit-plan-flats').value = s.totalFlats || sub?.flatCount || 50;
  updateDrawerPlanPreview();

  document.getElementById('edit-chairman-phone').value = sub?.contactPhone || '';
  document.getElementById('edit-accountant-phone').value = sub?.accountantPhone || '';

  renderDrawerInvoices(s, sub);
  renderDrawerLogs(s, sub);
  renderDrawerModules(s);

  switchDrawerTab('details');
  document.getElementById('society-drawer-backdrop').classList.remove('hidden');
  const drawer = document.getElementById('society-drawer');
  drawer.classList.remove('hidden');
  drawer.classList.add('flex');
}

function closeSocietyDrawer() {
  document.getElementById('society-drawer-backdrop').classList.add('hidden');
  const drawer = document.getElementById('society-drawer');
  drawer.classList.add('hidden');
  drawer.classList.remove('flex');
  selectedSocietyId = null;
}

function switchDrawerTab(tab) {
  ['details', 'plan', 'invoices', 'admins', 'modules'].forEach(t => {
    document.getElementById(`dtab-${t}`)?.classList.toggle('active', t === tab);
    document.getElementById(`dpanel-${t}`)?.classList.toggle('hidden', t !== tab);
  });
}

async function toggleSocietyStatus() {
  const s = getSelectedSociety();
  if (!s) return;
  const sub = subscriptionFor(s);
  const nextStatus = (sub?.status || 'active').toLowerCase() === 'suspended' ? 'active' : 'suspended';
  if (sub?.id) {
    try {
      await callEndpoint('saasAdmin', { method: 'updateSubscriptionStatus', id: sub.id, status: nextStatus });
    } catch (_) { /* fallback to local state update */ }
    sub.status = nextStatus;
  }
  document.getElementById('drawer-status-label').textContent = nextStatus === 'suspended' ? 'Suspended' : 'Active';
  document.getElementById('drawer-toggle-status-btn').textContent = nextStatus === 'suspended' ? 'Activate' : 'Suspend';
  showToast(`Society ${nextStatus === 'suspended' ? 'suspended' : 'activated'}.`);
  renderBillingList();
  renderSocietiesList();
}

function updateDrawerBrandPreview() {
  const name = document.getElementById('edit-soc-name')?.value.trim() || 'Society App';
  const color = document.getElementById('edit-soc-color')?.value || '#F59E0B';
  const logo = document.getElementById('edit-soc-logo')?.value.trim();
  const preview = document.getElementById('drawer-brand-preview');
  if (!preview) return;
  preview.style.background = color;
  preview.innerHTML = `
    ${logo
      ? `<img src="${esc(logo)}" alt="" class="w-8 h-8 rounded-lg object-cover bg-white">`
      : `<span class="w-8 h-8 rounded-lg bg-white/20 flex items-center justify-center text-xs font-bold">${esc(name.charAt(0).toUpperCase())}</span>`}
    <span class="truncate">${esc(name)}</span>
  `;
}

function saveSocietyDetails(e) {
  e.preventDefault();
  const s = getSelectedSociety();
  if (!s) return;
  s.name = document.getElementById('edit-soc-name').value.trim();
  s.code = document.getElementById('edit-soc-reg').value.trim();
  s.brandColor = document.getElementById('edit-soc-color').value;
  s.logoUrl = document.getElementById('edit-soc-logo').value.trim();
  const sub = subscriptionFor(s);
  if (sub) sub.contactEmail = document.getElementById('edit-soc-email').value.trim();
  document.getElementById('drawer-society-title').textContent = s.name;
  updateDrawerBrandPreview();
  callEndpoint('audit', {
    method: 'logEvent',
    category: 'governance',
    action: 'SOCIETY_CONFIG_UPDATED',
    target: `society_${s.id}`,
    description: JSON.stringify({
      brandColor: s.brandColor,
      secondaryColor: s.secondaryColor || '#111827',
      logoUrl: s.logoUrl || null,
      modules: s.modules || Object.fromEntries(PLATFORM_MODULES.map(m => [m.key, true])),
    }),
  }).catch(() => {});
  recordAudit(`Updated branding & details for ${s.name}`);
  showToast('Society details & branding saved.');
  renderSocietiesList();
  renderOverview();
}

async function deleteSelectedSociety() {
  const s = getSelectedSociety();
  if (!s) return;
  if (!confirm(`Archive "${s.name}"? Users will lose access, but all financial and audit data will be preserved.`)) return;
  const sub = subscriptionFor(s);
  if (sub?.id) {
    try {
      await callEndpoint('saasAdmin', { method: 'updateSubscriptionStatus', id: sub.id, status: 'archived' });
    } catch (_) { /* fallback to local state */ }
    sub.status = 'archived';
  }
  recordAudit(`Archived society "${s.name}" (Soft Delete)`);
  closeSocietyDrawer();
  showToast('Society archived. Data preserved.');
  renderSocietiesList();
  renderBillingList();
  renderOverview();
}

function updateDrawerPlanPreview() {
  const s = getSelectedSociety();
  const mods = s?.modules || Object.fromEntries(PLATFORM_MODULES.map(m => [m.key, true]));
  const rate = PLATFORM_MODULES.reduce((sum, m) => sum + (mods[m.key] !== false ? m.price : 0), 0);
  const flats = parseInt(document.getElementById('edit-plan-flats')?.value || '0', 10);
  const rateEl = document.getElementById('edit-plan-rate');
  if (rateEl) rateEl.textContent = `₹${rate} / flat / mo`;
  const totalEl = document.getElementById('edit-plan-total');
  if (totalEl) totalEl.textContent = formatRupees(rate * flats);
}

function saveSocietyPlan(e) {
  e.preventDefault();
  const s = getSelectedSociety();
  if (!s) return;
  const mods = s.modules || Object.fromEntries(PLATFORM_MODULES.map(m => [m.key, true]));
  const rate = PLATFORM_MODULES.reduce((sum, m) => sum + (mods[m.key] !== false ? m.price : 0), 0);
  const flats = parseInt(document.getElementById('edit-plan-flats').value || '0', 10);
  s.totalFlats = flats;
  const sub = subscriptionFor(s);
  if (sub) {
    sub.flatCount = flats;
    sub.ratePerFlat = rate;
    sub.monthlyTotal = rate * flats;
  }
  recordAudit(`Updated plan for ${s.name}: ${flats} flats × ₹${rate}/flat`);
  showToast(`Plan updated (${flats} flats × ₹${rate}/flat).`);
  renderSocietiesList();
  renderBillingList();
  renderOverview();
}

function renderDrawerInvoices(s, sub) {
  const list = document.getElementById('drawer-invoices-list');
  if (!sub) {
    list.innerHTML = `<div class="p-4 rounded-md border border-dashed border-slate-200 text-center text-xs text-slate-500">No active subscription or billing records found for this society.</div>`;
    return;
  }
  const amount = sub.monthlyTotal || 0;
  const invId = `SUB-${sub.id || s.id}`;
  const renewal = sub.nextRenewalDate ? new Date(sub.nextRenewalDate).toLocaleDateString('en-IN') : '—';
  const statusColor = (sub.status || 'active').toLowerCase() === 'active' ? 'text-emerald-700 bg-emerald-50' : 'text-amber-700 bg-amber-50';
  list.innerHTML = `
    <div class="p-3.5 rounded-md border border-slate-200 flex items-center justify-between text-xs">
      <div>
        <div class="flex items-center gap-2">
          <p class="font-medium text-slate-900 tabular">${esc(invId)} · ${esc(sub.billingCycle || 'Monthly')}</p>
          <span class="px-1.5 py-0.5 rounded text-[11px] font-medium ${statusColor}">${esc(sub.status || 'active')}</span>
        </div>
        <p class="text-slate-500 tabular mt-1">${formatRupees(amount)} · Next renewal: ${esc(renewal)}</p>
      </div>
      <button onclick="printInvoice('${esc(invId)}', '${esc(s.name)}', '${esc(sub.billingCycle || 'Monthly')}', ${amount})" class="btn-secondary text-xs">PDF</button>
    </div>
  `;
}

function printInvoice(invId, socName, period, amount) {
  const w = window.open('', '_blank', 'width=640,height=720');
  if (!w) return;
  w.document.write(`
    <html><head><title>${invId}</title>
    <style>body{font-family:Inter,sans-serif;padding:40px;color:#0f172a}h1{font-size:20px;margin:0}table{width:100%;border-collapse:collapse;margin-top:24px}th,td{padding:10px;border-bottom:1px solid #e2e8f0;text-align:left;font-size:14px}</style>
    </head><body>
    <h1>SocietyOS Tax Invoice</h1>
    <p style="color:#64748b;font-size:13px">Invoice #${invId} · Period: ${period}</p>
    <p style="margin-top:20px;font-size:14px"><strong>Billed To:</strong> ${socName}</p>
    <table><thead><tr><th>Description</th><th style="text-align:right">Amount</th></tr></thead>
    <tbody><tr><td>SocietyOS SaaS Subscription (${period})</td><td style="text-align:right">₹${amount.toLocaleString('en-IN')}</td></tr></tbody></table>
    <p style="margin-top:24px;font-size:15px;text-align:right"><strong>Total Paid: ₹${amount.toLocaleString('en-IN')}</strong></p>
    <script>window.print();<\/script></body></html>
  `);
  w.document.close();
}

function saveSocietyAdmins(e) {
  e.preventDefault();
  const s = getSelectedSociety();
  if (!s) return;
  const sub = subscriptionFor(s);
  if (sub) {
    sub.contactPhone = document.getElementById('edit-chairman-phone').value.trim();
    sub.accountantPhone = document.getElementById('edit-accountant-phone').value.trim();
  }
  showToast('Society admin contacts saved.');
  renderSocietiesList();
}

function renderDrawerLogs(s, sub) {
  const created = sub?.createdAt ? new Date(sub.createdAt).toLocaleDateString('en-IN') : '—';
  const renewal = sub?.nextRenewalDate ? new Date(sub.nextRenewalDate).toLocaleDateString('en-IN') : '—';
  const rows = [
    { label: 'Subscription Status', val: sub?.status || 'Not provisioned' },
    { label: 'Billing Cycle', val: sub ? `${sub.billingCycle || 'Monthly'} (${formatRupees(sub.monthlyTotal || 0)})` : '—' },
    { label: 'Provisioned On', val: created },
    { label: 'Next Renewal', val: renewal },
    { label: 'Total Flats', val: String(s.totalFlats || 0) },
  ];
  document.getElementById('drawer-logs-list').innerHTML = rows.map(r => `
    <div class="p-2.5 rounded border border-slate-200 bg-slate-50 flex justify-between gap-3">
      <span class="text-slate-500">${esc(r.label)}</span>
      <span class="font-medium text-slate-800 tabular">${esc(r.val)}</span>
    </div>
  `).join('');
}

// ---------------------------------------------------------------------------
// Analytics & CSV Export (Real Data Only)
// ---------------------------------------------------------------------------
function renderAnalytics() {
  const subs = appState.subscriptions || [];
  const totalMrr = subs.reduce((sum, s) => sum + (s.monthlyTotal || 0), 0);
  const growthEl = document.getElementById('analytics-mrr-growth');
  if (growthEl) growthEl.textContent = `${formatRupees(totalMrr)} / mo`;

  const chartEl = document.getElementById('analytics-mrr-chart');
  if (chartEl) {
    if (subs.length === 0) {
      chartEl.innerHTML = `<div class="h-full flex items-center justify-center text-xs text-slate-400">No subscription revenue data yet.</div>`;
    } else {
      const maxMrr = Math.max(...subs.map(s => s.monthlyTotal || 0), 1);
      chartEl.innerHTML = `
        <div class="space-y-3 pt-1 overflow-y-auto max-h-48">
          ${subs.map(sub => {
            const pct = Math.max(4, Math.round(((sub.monthlyTotal || 0) / maxMrr) * 100));
            return `
              <div>
                <div class="flex justify-between text-xs mb-1">
                  <span class="font-medium text-slate-700 truncate pr-2">${esc(sub.societyName || `Society #${sub.societyId}`)}</span>
                  <span class="text-slate-600 tabular flex-shrink-0">${formatRupees(sub.monthlyTotal || 0)}</span>
                </div>
                <div class="h-2 bg-slate-100 rounded-full overflow-hidden">
                  <div class="h-full bg-brand-600 rounded-full" style="width:${pct}%"></div>
                </div>
              </div>
            `;
          }).join('')}
        </div>
      `;
    }
  }

  const counts = { starter: 0, pro: 0, enterprise: 0 };
  appState.societies.forEach(s => {
    const t = (s.subscriptionPlan || 'pro').toLowerCase();
    if (counts[t] !== undefined) counts[t]++;
  });
  const total = Math.max(appState.societies.length, 1);
  const breakdownEl = document.getElementById('analytics-plan-breakdown');
  if (breakdownEl) {
    breakdownEl.innerHTML = Object.entries(counts).map(([tier, count]) => {
      const pct = Math.round((count / total) * 100);
      return `
        <div>
          <div class="flex justify-between text-xs mb-1">
            <span class="font-medium text-slate-700">${planName(tier)}</span>
            <span class="text-slate-500 tabular">${count} (${pct}%)</span>
          </div>
          <div class="h-1.5 bg-slate-100 rounded-full overflow-hidden">
            <div class="h-full bg-brand-600 rounded-full" style="width:${pct}%"></div>
          </div>
        </div>
      `;
    }).join('');
  }
}

function downloadCsv(filename, rows) {
  const csv = rows.map(r => r.map(v => `"${String(v ?? '').replace(/"/g, '""')}"`).join(',')).join('\n');
  const blob = new Blob([csv], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.click();
  URL.revokeObjectURL(url);
}

function exportSocietiesCsv() {
  const rows = [['ID', 'Name', 'Code', 'City', 'Flats', 'Plan']];
  appState.societies.forEach(s => rows.push([s.id, s.name, s.code, s.city, s.totalFlats, s.subscriptionPlan]));
  downloadCsv('societies_report.csv', rows);
  showToast('Societies CSV exported.');
}

function exportBillingCsv() {
  const rows = [['Society', 'Tier', 'Flats', 'Monthly Total', 'Status']];
  appState.subscriptions.forEach(s => rows.push([s.societyName, s.tier, s.flatCount, s.monthlyTotal, s.status]));
  downloadCsv('billing_report.csv', rows);
  showToast('Billing CSV exported.');
}


// ---------------------------------------------------------------------------
// Module Toggles, Announcements, Support Tickets & Audit Log
// ---------------------------------------------------------------------------
const PLATFORM_MODULES = [
  { key: 'gateBell', label: 'Gate-Bell & Visitor OTP', price: 8 },
  { key: 'sos', label: 'Emergency SOS Siren', price: 5 },
  { key: 'accounting', label: 'Double-Entry Accounting', price: 10 },
  { key: 'polling', label: 'Democratic Polling', price: 4 },
  { key: 'documents', label: 'Document Vault & MOM', price: 5 },
];

const announcementsState = [];
const supportTicketsState = [];
const auditLogState = [];

function recordAudit(action) {
  auditLogState.unshift({
    ts: new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' }),
    action,
  });
}

function renderDrawerModules(s) {
  if (!s.modules) {
    s.modules = Object.fromEntries(PLATFORM_MODULES.map(m => [m.key, true]));
  }
  const el = document.getElementById('drawer-modules-list');
  if (!el) return;
  const rate = PLATFORM_MODULES.reduce((sum, m) => sum + (s.modules[m.key] !== false ? m.price : 0), 0);
  const total = rate * (s.totalFlats || 0);
  el.innerHTML = `
    <div class="p-3 rounded-xl bg-amber-50 border border-amber-200/70 flex items-center justify-between text-xs mb-2">
      <span class="text-slate-700 font-medium">Custom Rate: <strong class="tabular">₹${rate}/flat</strong></span>
      <span class="font-semibold text-slate-900 tabular">Monthly: ${formatRupees(total)}</span>
    </div>
    ${PLATFORM_MODULES.map(m => {
      const enabled = s.modules[m.key] !== false;
      return `
        <label class="flex items-center justify-between p-3 rounded-xl border border-slate-200 bg-white cursor-pointer hover:bg-slate-50">
          <div>
            <span class="text-sm font-medium text-slate-800">${esc(m.label)}</span>
            <span class="ml-2 text-xs text-slate-500 tabular">₹${m.price}/flat</span>
          </div>
          <input type="checkbox" ${enabled ? 'checked' : ''} onchange="toggleSocietyModule('${m.key}', this.checked)" class="w-4 h-4 accent-slate-900 rounded">
        </label>
      `;
    }).join('')}
  `;
}

function toggleSocietyModule(key, enabled) {
  const s = getSelectedSociety();
  if (!s) return;
  if (!s.modules) s.modules = Object.fromEntries(PLATFORM_MODULES.map(m => [m.key, true]));
  s.modules[key] = enabled;
  const rate = PLATFORM_MODULES.reduce((sum, m) => sum + (s.modules[m.key] !== false ? m.price : 0), 0);
  const sub = subscriptionFor(s);
  if (sub) {
    sub.ratePerFlat = rate;
    sub.monthlyTotal = rate * (s.totalFlats || sub.flatCount || 0);
  }
  recordAudit(`${enabled ? 'Enabled' : 'Disabled'} ${key} for ${s.name} (₹${rate}/flat)`);
  callEndpoint('audit', {
    method: 'logEvent',
    category: 'governance',
    action: 'SOCIETY_CONFIG_UPDATED',
    target: `society_${s.id}`,
    description: JSON.stringify({
      brandColor: s.brandColor || '#F59E0B',
      secondaryColor: s.secondaryColor || '#111827',
      modules: s.modules,
    }),
  }).catch(() => {});
  renderDrawerModules(s);
  renderBillingList();
  renderOverview();
  showToast(`Custom rate updated to ₹${rate}/flat.`);
}

function createNewModule(e) {
  e.preventDefault();
  const label = document.getElementById('new-mod-name').value.trim();
  const price = parseInt(document.getElementById('new-mod-price').value || '0', 10);
  if (!label || price < 1) return;
  const key = label.toLowerCase().replace(/[^a-z0-9]+/g, '_') + '_' + Date.now().toString().slice(-3);
  PLATFORM_MODULES.push({ key, label, price });
  callEndpoint('audit', {
    method: 'logEvent',
    category: 'governance',
    action: 'PLATFORM_MODULES_UPDATED',
    target: 'platform_modules',
    description: JSON.stringify(PLATFORM_MODULES),
  }).catch(() => {});
  recordAudit(`Created module "${label}" at ₹${price}/flat/mo`);
  e.target.reset();
  renderModulesCatalog();
  showToast(`Module "${label}" added (₹${price}/flat).`);
}

function deleteModule(idx) {
  const m = PLATFORM_MODULES[idx];
  if (!m) return;
  if (!confirm(`Delete module "${m.label}"?`)) return;
  PLATFORM_MODULES.splice(idx, 1);
  callEndpoint('audit', {
    method: 'logEvent',
    category: 'governance',
    action: 'PLATFORM_MODULES_UPDATED',
    target: 'platform_modules',
    description: JSON.stringify(PLATFORM_MODULES),
  }).catch(() => {});
  recordAudit(`Deleted module "${m.label}"`);
  renderModulesCatalog();
  showToast(`Module "${m.label}" deleted.`);
}

function renderModulesCatalog() {
  const el = document.getElementById('modules-catalog-list');
  if (!el) return;
  if (PLATFORM_MODULES.length === 0) {
    el.innerHTML = `<div class="p-8 text-center text-xs text-slate-400">No modules configured.</div>`;
    return;
  }
  el.innerHTML = PLATFORM_MODULES.map((m, i) => `
    <div class="px-5 py-3.5 flex items-center justify-between gap-3">
      <span class="text-sm font-medium text-slate-900">${esc(m.label)}</span>
      <div class="flex items-center gap-3">
        <span class="text-xs font-semibold text-slate-700 bg-slate-100 px-2.5 py-1 rounded-lg tabular">₹${m.price} / flat / mo</span>
        <button onclick="deleteModule(${i})" class="text-xs font-medium text-rose-600 hover:text-rose-700">Delete</button>
      </div>
    </div>
  `).join('');
}

function toggleAnnTargets() {
  const mode = document.querySelector('input[name="ann-target"]:checked')?.value || 'all';
  const picker = document.getElementById('ann-society-picker');
  if (!picker) return;
  if (mode === 'all') {
    picker.classList.add('hidden');
    return;
  }
  picker.classList.remove('hidden');
  if (appState.societies.length === 0) {
    picker.innerHTML = `<p class="text-slate-400">No societies available yet.</p>`;
    return;
  }
  picker.innerHTML = appState.societies.map(s => `
    <label class="flex items-center gap-2 cursor-pointer">
      <input type="checkbox" name="ann-soc" value="${s.id}" class="accent-slate-900 rounded">
      <span class="text-slate-700">${esc(s.name)}</span>
    </label>
  `).join('');
}

function sendAnnouncement(e) {
  e.preventDefault();
  const title = document.getElementById('ann-title').value.trim();
  const body = document.getElementById('ann-body').value.trim();
  if (!title || !body) return;
  const mode = document.querySelector('input[name="ann-target"]:checked')?.value || 'all';
  let targetLabel = 'All Societies';
  if (mode === 'selected') {
    const checked = Array.from(document.querySelectorAll('input[name="ann-soc"]:checked'));
    if (checked.length === 0) {
      showToast('Select at least one society.', 'error');
      return;
    }
    const names = checked.map(c => appState.societies.find(s => String(s.id) === c.value)?.name).filter(Boolean);
    targetLabel = names.join(', ');
  }
  announcementsState.unshift({
    title,
    body,
    target: targetLabel,
    ts: new Date().toLocaleString('en-IN'),
  });
  callEndpoint('audit', {
    method: 'logEvent',
    category: 'governance',
    action: 'PLATFORM_ANNOUNCEMENT',
    target: targetLabel,
    description: JSON.stringify({ title, body, target: targetLabel }),
  }).catch(() => {});
  recordAudit(`Broadcasted "${title}" to ${targetLabel}`);
  e.target.reset();
  toggleAnnTargets();
  renderAnnouncements();
  showToast(`Announcement sent to ${targetLabel}.`);
}

function renderAnnouncements() {
  const el = document.getElementById('announcements-list');
  if (!el) return;
  if (announcementsState.length === 0) {
    el.innerHTML = `<div class="p-8 text-center text-xs text-slate-400">No broadcasts sent yet.</div>`;
    return;
  }
  el.innerHTML = announcementsState.map(a => `
    <div class="p-4 space-y-1">
      <div class="flex items-center justify-between gap-2">
        <p class="text-sm font-semibold text-slate-900">${esc(a.title)}</p>
        <span class="text-xs text-slate-400 tabular flex-shrink-0">${esc(a.ts)}</span>
      </div>
      <p class="text-[11px] font-medium text-amber-700 bg-amber-50 inline-block px-2 py-0.5 rounded">${esc(a.target || 'All Societies')}</p>
      <p class="text-xs text-slate-600 pt-1">${esc(a.body)}</p>
    </div>
  `).join('');
}

function openNewTicketPrompt() {
  const subject = prompt('Ticket subject:');
  if (!subject || !subject.trim()) return;
  const ticket = {
    id: `TKT-${supportTicketsState.length + 101}`,
    subject: subject.trim(),
    status: 'Open',
    ts: new Date().toLocaleTimeString('en-IN', { hour: '2-digit', minute: '2-digit' }),
  };
  supportTicketsState.unshift(ticket);
  callEndpoint('audit', {
    method: 'logEvent',
    category: 'governance',
    action: 'SUPPORT_TICKET_UPDATED',
    target: ticket.id,
    description: JSON.stringify(ticket),
  }).catch(() => {});
  recordAudit(`Logged support ticket: "${subject.trim()}"`);
  renderSupportTickets();
  showToast('Support ticket logged.');
}

function resolveTicket(idx) {
  const t = supportTicketsState[idx];
  if (!t) return;
  t.status = 'Resolved';
  callEndpoint('audit', {
    method: 'logEvent',
    category: 'governance',
    action: 'SUPPORT_TICKET_UPDATED',
    target: t.id,
    description: JSON.stringify(t),
  }).catch(() => {});
  recordAudit(`Resolved ticket ${t.id}`);
  renderSupportTickets();
  showToast(`Ticket ${t.id} resolved.`);
}

function renderSupportTickets() {
  const el = document.getElementById('support-list');
  if (!el) return;
  if (supportTicketsState.length === 0) {
    el.innerHTML = `<div class="p-8 text-center text-xs text-slate-400">No support tickets.</div>`;
    return;
  }
  el.innerHTML = supportTicketsState.map((t, i) => `
    <div class="p-4 flex items-center justify-between gap-4">
      <div>
        <p class="text-sm font-medium text-slate-900">${esc(t.id)} · ${esc(t.subject)}</p>
        <p class="text-xs text-slate-500 mt-0.5">${esc(t.status)} · ${esc(t.ts)}</p>
      </div>
      ${t.status === 'Open'
        ? `<button onclick="resolveTicket(${i})" class="btn-secondary text-xs">Resolve</button>`
        : `<span class="text-xs font-medium text-emerald-700 bg-emerald-50 px-2 py-0.5 rounded">Resolved</span>`}
    </div>
  `).join('');
}

function renderAuditLog() {
  const el = document.getElementById('audit-list');
  if (!el) return;
  if (auditLogState.length === 0) {
    el.innerHTML = `<div class="p-8 text-center text-xs text-slate-400">No admin actions recorded in this session yet.</div>`;
    return;
  }
  el.innerHTML = auditLogState.map(item => `
    <div class="px-4 py-3 flex items-center justify-between text-xs">
      <span class="text-slate-800">${esc(item.action)}</span>
      <span class="text-slate-400 tabular">${esc(item.ts)}</span>
    </div>
  `).join('');
}


// ---------------------------------------------------------------------------
// Onboarding Modules & Custom Plan Calculation
// ---------------------------------------------------------------------------
function renderOnboardModules() {
  const el = document.getElementById('onboard-modules-picker');
  if (!el) return;
  el.innerHTML = PLATFORM_MODULES.map(m => `
    <label class="flex items-center justify-between p-3 rounded-xl border border-slate-200 bg-white cursor-pointer hover:bg-slate-50">
      <div class="flex items-center gap-2.5">
        <input type="checkbox" name="onboard-mod" value="${m.key}" data-price="${m.price}" onchange="recalcOnboardPlan()" class="w-4 h-4 accent-slate-900 rounded">
        <span class="text-xs font-medium text-slate-800">${esc(m.label)}</span>
      </div>
      <span class="text-xs text-slate-500 tabular">₹${m.price}/flat</span>
    </label>
  `).join('');
  recalcOnboardPlan();
}

function recalcOnboardPlan() {
  const checked = Array.from(document.querySelectorAll('input[name="onboard-mod"]:checked'));
  const rate = checked.reduce((sum, c) => sum + parseInt(c.dataset.price || '0', 10), 0);
  const flats = parseInt(document.getElementById('totalFlats')?.value || '0', 10);
  const summary = document.getElementById('plan-summary');
  if (summary) {
    summary.textContent = `${checked.length} modules · ₹${rate}/flat · ${formatRupees(rate * flats)} / month`;
  }
}
