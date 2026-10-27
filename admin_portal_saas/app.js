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
  return sessionStorage.getItem(TOKEN_KEY);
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
    const res = await callEndpoint('auth', { method: 'sendOtp', phone });
    if (!res.success) {
      showToast(res.message || "Couldn't send the code.", 'error');
      return;
    }
    document.getElementById('signin-otp-hint').textContent = res.message || '';
    document.getElementById('signin-phone-form').classList.add('hidden');
    document.getElementById('signin-otp-form').classList.remove('hidden');
    document.getElementById('signin-otp').focus();
  } catch (err) {
    showToast("Can't reach the server. Check that the backend is running.", 'error');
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
    sessionStorage.setItem(TOKEN_KEY, res.token);
    showSignIn(false);
    resetSignIn();
    await fetchInitialData();
  } catch (err) {
    showToast("Can't reach the server. Check that the backend is running.", 'error');
  } finally {
    btn.disabled = false;
  }
}

function signOut() {
  sessionStorage.removeItem(TOKEN_KEY);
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
  ['overview', 'societies', 'billing'].forEach(t => {
    document.getElementById(`nav-${t}`)?.classList.toggle('active', t === navTab);
  });
  ['overview', 'societies', 'billing', 'add-society'].forEach(t => {
    document.getElementById(`view-${t}`)?.classList.toggle('hidden', t !== tabId);
  });

  const isForm = tabId === 'add-society';
  document.getElementById('top-title').textContent = TAB_TITLES[tabId] || '';
  document.getElementById('btn-add-header').classList.toggle('hidden', isForm);
  document.getElementById('btn-back').classList.toggle('hidden', !isForm);

  if (tabId === 'overview') renderOverview();
  if (tabId === 'societies') renderSocietiesList();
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
    const [subscriptions, metrics] = await Promise.all([
      callEndpoint('saasAdmin', { method: 'getAllSubscriptions' }),
      callEndpoint('saasAdmin', { method: 'getMetricSummary' }),
    ]);
    appState.societies = societies || [];
    appState.subscriptions = subscriptions || [];
    appState.metrics = metrics;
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
  const planTier = document.querySelector('input[name="planTier"]:checked')?.value || 'pro';
  const adminName = value('adminName');
  const adminPhone = value('adminPhone');
  const adminFlat = value('adminFlat').toUpperCase();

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
      createdAt: new Date().toISOString(),
    },
    adminName,
    adminPhone,
    adminEmail: `${value('adminEmail')}#${adminFlat}`,
    planName: planTier,
  };

  try {
    const created = await callEndpoint('society', payload);

    document.getElementById('modal-society-name').textContent = created.name;
    document.getElementById('modal-reg-no').textContent = regNumber;
    document.getElementById('modal-admin-name').textContent = adminName;
    document.getElementById('modal-admin-phone').textContent = adminPhone;
    document.getElementById('modal-plan').textContent = PLAN_NAMES[planTier];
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
