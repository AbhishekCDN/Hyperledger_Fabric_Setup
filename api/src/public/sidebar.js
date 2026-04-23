// Sidebar inject karo har page pe
function injectSidebar(activePage) {
  const sidebar = `
  <aside class="sidebar">
    <div class="sidebar-logo">
      <div class="logo-icon">⬡</div>
      <div><div class="logo-text">FabricNet</div><div class="logo-sub">ADMIN CONSOLE</div></div>
    </div>
    <nav class="nav">
      <div class="nav-section-label">OVERVIEW</div>
      <a href="dashboard.html" class="nav-item ${activePage==='dashboard'?'active':''}">
        <span class="nav-icon">◈</span> Dashboard
      </a>
      <div class="nav-section-label">ORGANIZATIONS</div>
      <a href="enroll.html" class="nav-item ${activePage==='enroll'?'active':''}">
        <span class="nav-icon">➕</span> Enroll Org
      </a>
      <a href="orgs.html" class="nav-item ${activePage==='orgs'?'active':''}">
        <span class="nav-icon">🏢</span> View Orgs
      </a>
      <div class="nav-section-label">IDENTITY</div>
      <a href="users.html" class="nav-item ${activePage==='users'?'active':''}">
        <span class="nav-icon">👥</span> Users
      </a>
      <div class="nav-section-label">BLOCKCHAIN</div>
      <a href="chaincode.html" class="nav-item ${activePage==='chaincode'?'active':''}">
        <span class="nav-icon">📦</span> Chaincode
      </a>
    </nav>
    <div class="sidebar-bottom">
      <div class="user-chip">
        <div class="user-avatar">A</div>
        <div><div class="user-name" id="userName">admin</div><div class="user-role">ADMIN</div></div>
        <button class="logout-btn" onclick="logout()" title="Logout">⏻</button>
      </div>
    </div>
  </aside>`
  document.body.insertAdjacentHTML('afterbegin', sidebar)
}