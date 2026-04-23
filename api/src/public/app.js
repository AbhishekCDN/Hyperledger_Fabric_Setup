// ── Config ────────────────────────────────────────────────
const API = 'http://localhost:3000'  // ← tera backend port

// ── Token helpers ─────────────────────────────────────────
const getToken = ()       => localStorage.getItem('fab_token')
const getUser  = ()       => localStorage.getItem('fab_user')
const setAuth  = (t, u)   => { localStorage.setItem('fab_token', t); localStorage.setItem('fab_user', u) }
const clearAuth = ()      => { localStorage.removeItem('fab_token'); localStorage.removeItem('fab_user') }

// ── Auth guard — call on every protected page ─────────────
function requireAuth() {
  if (!getToken()) { window.location.href = '/login.html'; return false }
  // Fill user chip
  const el = document.getElementById('userName')
  if (el) el.textContent = getUser() || 'admin'
  return true
}

// ── Fetch wrapper ─────────────────────────────────────────
async function apiFetch(path, options = {}) {
  const res = await fetch(`${API}${path}`, {
    ...options,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${getToken()}`,
      ...(options.headers || {})
    }
  })
  if (res.status === 401) { clearAuth(); window.location.href = '/login.html'; return null }
  return res.json()
}

// ── Toast ─────────────────────────────────────────────────
function toast(msg, type = 'success') {
  let wrap = document.getElementById('toastWrap')
  if (!wrap) {
    wrap = document.createElement('div')
    wrap.id = 'toastWrap'
    wrap.className = 'toast-wrap'
    document.body.appendChild(wrap)
  }
  const icons = { success: '✅', error: '❌', info: 'ℹ️' }
  const t = document.createElement('div')
  t.className = `toast ${type}`
  t.innerHTML = `<span>${icons[type]}</span><span class="toast-msg">${msg}</span>`
  wrap.appendChild(t)
  setTimeout(() => { t.style.opacity = '0'; t.style.transform = 'translateX(16px)'; t.style.transition = 'all .3s'; setTimeout(() => t.remove(), 300) }, 3000)
}

// ── Modal helpers ─────────────────────────────────────────
function openModal(id)  { document.getElementById(id)?.classList.add('open') }
function closeModal(id) { document.getElementById(id)?.classList.remove('open') }
document.addEventListener('click', e => {
  if (e.target.classList.contains('modal-overlay')) e.target.classList.remove('open')
})

// ── Logout ────────────────────────────────────────────────
function logout() { clearAuth(); window.location.href = '/login.html' }

// ── Active nav highlight ──────────────────────────────────
document.addEventListener('DOMContentLoaded', () => {
  const page = window.location.pathname.split('/').pop()
  document.querySelectorAll('.nav-item').forEach(el => {
    if (el.getAttribute('href') === page) el.classList.add('active')
  })
})