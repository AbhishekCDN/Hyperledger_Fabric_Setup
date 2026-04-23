// Shared auth + nav helper — sabhi pages include karenge
const API = '';  // same origin

function getToken() { return localStorage.getItem('fab_token'); }
function getUser()  { return localStorage.getItem('fab_user') || 'admin'; }

function requireAuth() {
  if (!getToken()) window.location = '/login.html';
}

function logout() {
  localStorage.removeItem('fab_token');
  localStorage.removeItem('fab_user');
  window.location = '/login.html';
}

async function apiFetch(url, opts = {}) {
  const res = await fetch(url, {
    ...opts,
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Bearer ${getToken()}`,
      ...(opts.headers || {})
    }
  });
  if (res.status === 401) { logout(); return; }
  return res.json();
}

function navHTML(active) {
  const links = [
    { href: '/dashboard.html',  icon: '▦',  label: 'Dashboard'  },
    { href: '/orgs.html',       icon: '⬡',  label: 'Orgs'       },
    { href: '/enroll.html',     icon: '+',  label: 'Enroll Org' },
    { href: '/users.html',      icon: '👤', label: 'Users'      },
    { href: '/chaincode.html',  icon: '⟳',  label: 'Chaincode'  },
    { href: '/channels.html',   icon: '📡', label: 'Channels'   },
  ];
  return `
  <nav class="sidebar">
    <div class="sidebar-logo">
      <div class="s-icon">⬡</div>
      <div>
        <div class="s-name">FabricNet</div>
        <div class="s-sub">ADMIN</div>
      </div>
    </div>
    <div class="nav-links">
      ${links.map(l => `
        <a href="${l.href}" class="nav-link ${active === l.label ? 'active' : ''}">
          <span class="nav-icon">${l.icon}</span>
          <span>${l.label}</span>
        </a>`).join('')}
    </div>
    <div class="sidebar-footer">
      <div class="admin-row">
        <div class="admin-dot"></div>
        <span class="admin-name">${getUser()}</span>
      </div>
      <button class="logout-btn" onclick="logout()">Logout</button>
    </div>
  </nav>`;
}

const NAV_CSS = `
  .layout{display:flex;min-height:100vh;}
  .sidebar{width:220px;background:#0a0f1e;border-right:1px solid #1e2d45;
    display:flex;flex-direction:column;position:fixed;top:0;left:0;height:100vh;z-index:50;}
  .sidebar-logo{display:flex;align-items:center;gap:10px;padding:20px 18px;
    border-bottom:1px solid #1e2d45;}
  .s-icon{width:34px;height:34px;background:linear-gradient(135deg,#00d4ff,#0090cc);
    border-radius:9px;display:flex;align-items:center;justify-content:center;font-size:18px;}
  .s-name{font-size:15px;font-weight:800;color:#e2eaf5;}
  .s-sub{font-size:9px;color:#3d5475;font-family:'JetBrains Mono',monospace;letter-spacing:2px;}
  .nav-links{flex:1;padding:16px 10px;display:flex;flex-direction:column;gap:4px;}
  .nav-link{display:flex;align-items:center;gap:10px;padding:10px 12px;border-radius:9px;
    color:#7a92b3;text-decoration:none;font-size:13px;font-weight:700;transition:all 0.2s;}
  .nav-link:hover{background:#111827;color:#e2eaf5;}
  .nav-link.active{background:rgba(0,212,255,0.1);color:#00d4ff;border:1px solid rgba(0,212,255,0.15);}
  .nav-icon{width:20px;text-align:center;font-size:15px;}
  .sidebar-footer{padding:16px;border-top:1px solid #1e2d45;}
  .admin-row{display:flex;align-items:center;gap:8px;margin-bottom:10px;}
  .admin-dot{width:7px;height:7px;border-radius:50%;background:#00ff88;animation:blink 2s infinite;}
  @keyframes blink{0%,100%{opacity:1}50%{opacity:0.3}}
  .admin-name{font-size:12px;color:#7a92b3;font-family:'JetBrains Mono',monospace;}
  .logout-btn{width:100%;padding:8px;background:transparent;border:1px solid #1e2d45;
    border-radius:7px;color:#7a92b3;font-family:'Syne',sans-serif;font-size:12px;
    font-weight:700;cursor:pointer;transition:all 0.2s;}
  .logout-btn:hover{border-color:#243452;color:#e2eaf5;}
  .main-content{margin-left:220px;flex:1;padding:32px;max-width:calc(100% - 220px);}
`;