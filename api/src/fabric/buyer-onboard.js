'use strict'

const { execSync, spawnSync } = require('child_process')
const path = require('path')
const fs   = require('fs')
const { ROOT_DIR, CRYPTO_DIR, BUYERS_JSON } = require('../config/fabric.config')

const SCRIPTS_DIR = path.join(ROOT_DIR, 'network/scripts')
const DOCKER_DIR  = path.join(ROOT_DIR, 'network/docker')
const ENV_FILE    = path.join(ROOT_DIR, '.env')

// ── Helper: shell command run karo ────────────────────────────
function runCmd(cmd, opts = {}) {
  try {
    const out = execSync(cmd, {
      encoding : 'utf8',
      stdio    : ['pipe', 'pipe', 'pipe'],
      env      : { ...process.env },
      ...opts
    })
    return { ok: true, out: out.trim() }
  } catch (e) {
    return { ok: false, out: e.stdout?.trim() || '', err: e.stderr?.trim() || e.message }
  }
}

// ── Helper: script run karo ───────────────────────────────────
function runScript(scriptArgs, opts = {}) {
  const result = spawnSync('bash', scriptArgs, {
    encoding : 'utf8',
    stdio    : ['pipe', 'pipe', 'pipe'],
    env      : {
      ...process.env,
      PATH              : `${path.join(ROOT_DIR, 'bin')}:${process.env.PATH}`,
      FABRIC_PROJECT_ROOT : ROOT_DIR,
      FABRIC_CFG_PATH   : path.join(ROOT_DIR, 'network/config'),
      FABRIC_CA_CLIENT_HOME : CRYPTO_DIR,
    },
    ...opts
  })
  return {
    ok  : result.status === 0,
    out : result.stdout?.trim() || '',
    err : result.stderr?.trim() || ''
  }
}

// ── Validation ────────────────────────────────────────────────
function validateBuyerInput(buyerId, buyerName) {
  if (!buyerId)   throw new Error('buyerId is required')
  if (!buyerName) throw new Error('buyerName is required')
  if (!/^[a-z0-9]+$/.test(buyerId))
    throw new Error('buyerId must be lowercase alphanumeric only (e.g. buyer3)')
  if (['rgl', 'orderer'].includes(buyerId))
    throw new Error(`buyerId '${buyerId}' is reserved`)
}

// ── buyers.json operations ────────────────────────────────────
function readBuyers() {
  if (!fs.existsSync(BUYERS_JSON)) return { buyers: [] }
  const raw = fs.readFileSync(BUYERS_JSON, 'utf8').trim()
  if (!raw) return { buyers: [] }
  return JSON.parse(raw)
}

function buyerExists(buyerId) {
  return readBuyers().buyers.some(b => b.id === buyerId)
}

function getNextPorts() {
  const buyers = readBuyers().buyers
  if (buyers.length === 0) return { peerPort: 9051, couchPort: 6984, caPort: 8055 }

  const maxPeer  = Math.max(...buyers.map(b => b.peerPort))
  const maxCouch = Math.max(...buyers.map(b => b.couchPort))
  const maxCA    = Math.max(...buyers.map(b => b.caPort || 8054))

  // Next peer port — skip karo agar already allocated ho
  const { execSync: execS } = require('child_process')
  let nextPeer = maxPeer + 1000
  while (true) {
    try {
      const out = execS(`docker ps --format '{{.Ports}}' 2>/dev/null`, { encoding: 'utf8' })
      if (!out.includes(`0.0.0.0:${nextPeer}->`) && !out.includes(`:::${nextPeer}->`)) break
      nextPeer += 1000
    } catch { break }
  }

  // Next couch port — skip karo agar already allocated ho
  let nextCouch = maxCouch + 1000
  while (true) {
    try {
      const out = execS(`docker ps --format '{{.Ports}}' 2>/dev/null`, { encoding: 'utf8' })
      if (!out.includes(`0.0.0.0:${nextCouch}->`) && !out.includes(`:::${nextCouch}->`)) break
      nextCouch += 1000
    } catch { break }
  }

  return {
    peerPort  : nextPeer,
    couchPort : nextCouch,
    caPort    : maxCA + 1,
  }
}

function saveBuyer(buyerId, buyerName, peerPort, couchPort, caPort) {
  const data = readBuyers()
  data.buyers.push({
    id        : buyerId,
    name      : buyerName,
    channel   : `ch-rgl-${buyerId}`,
    peerPort,
    couchPort,
    caPort,
    status    : 'active',
    createdAt : new Date().toISOString()
  })
  fs.writeFileSync(BUYERS_JSON, JSON.stringify(data, null, 2))
}

// ── Phase 1: Crypto generate karo (script se) ─────────────���───
function generateCrypto(buyerId, buyerName) {
  const buyerDomain = `${buyerId}.internal`
  const peerCert    = path.join(CRYPTO_DIR,
    `peerOrganizations/${buyerDomain}/peers/peer0.${buyerDomain}/msp/signcerts/cert.pem`)

  // Already exist?
  if (fs.existsSync(peerCert)) {
    return { skipped: true, message: 'Crypto already exists' }
  }

  const result = runScript([
    '-c',
    `
      source "${SCRIPTS_DIR}/lib/utils.sh"
      source "${SCRIPTS_DIR}/lib/crypto.sh"
      generate_buyer_crypto "${ROOT_DIR}" "${buyerId}" "${buyerName}"
    `
  ])

  if (!result.ok) {
    throw new Error(`Crypto generation failed:\n${result.err}\n${result.out}`)
  }

  return { skipped: false, message: 'Crypto generated successfully' }
}

// ── Helper: Docker container IP get karo ──────────────────────
function getDockerIP(containerName) {
  const r = runCmd(
    `docker inspect "${containerName}" --format='{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' 2>/dev/null`
  )
  return (r.ok && r.out) ? r.out.trim().split('\n')[0] : null
}

// ── Helper: /etc/hosts mein entry add/update karo ─────────────
function setHostEntry(hostname, ip) {
  const hostsContent = fs.readFileSync('/etc/hosts', 'utf8')
  if (hostsContent.includes(hostname)) {
    // Update existing entry
    const r = runCmd(`sudo sed -i "s/.*${hostname}/${ip} ${hostname}/" /etc/hosts`)
    if (!r.ok) throw new Error(`Failed to update host: ${hostname}`)
  } else {
    // Add new entry
    const r = runCmd(`echo "${ip} ${hostname}" | sudo tee -a /etc/hosts`)
    if (!r.ok) throw new Error(`Failed to add host: ${hostname}`)
  }
}

// ── Phase 2: /etc/hosts update karo (placeholder — real IPs after docker start) ──
function updateHosts(buyerId) {
  // Placeholder entries — real IPs set honge refreshHosts() mein
  const domain    = `${buyerId}.internal`
  const peerHost  = `peer0.${domain}`
  const couchHost = `couchdb0.${domain}`
  const caHost    = `interca.${domain}`

  const hostsContent = fs.readFileSync('/etc/hosts', 'utf8')
  const toAdd = []

  if (!hostsContent.includes(peerHost))  toAdd.push(peerHost)
  if (!hostsContent.includes(couchHost)) toAdd.push(couchHost)
  if (!hostsContent.includes(caHost))    toAdd.push(caHost)

  for (const host of toAdd) {
    const r = runCmd(`echo "127.0.0.1 ${host}" | sudo tee -a /etc/hosts`)
    if (!r.ok) throw new Error(`Failed to add placeholder host: ${host}`)
  }

  return { skipped: toAdd.length === 0, message: toAdd.length ? `Added placeholders: ${toAdd.join(', ')}` : 'Hosts already exist' }
}

// ── Phase 3b: Docker IPs se /etc/hosts refresh karo ───────────
function refreshHosts(buyerId) {
  const domain = `${buyerId}.internal`

  // Naye buyer ke containers
  const containers = [
    `peer0.${domain}`,
    `couchdb0.${domain}`,
    `interca.${domain}`,
    // RGL core containers
    'peer0.rgl.internal',
    'orderer0.rgl-network.internal',
    'orderer1.rgl-network.internal',
    'orderer2.rgl-network.internal',
    'ca.rgl.internal',
  ]

  // FIX: Existing buyers ke peer containers bhi refresh karo
  // (restart ke baad unke IPs change ho jaate hain)
  const existingBuyers = readBuyers().buyers
  for (const buyer of existingBuyers) {
    const bd = `${buyer.id}.internal`
    containers.push(`peer0.${bd}`)
    containers.push(`couchdb0.${bd}`)
    containers.push(`interca.${bd}`)
  }

  const updated = []
  for (const container of containers) {
    const ip = getDockerIP(container)
    if (ip) {
      setHostEntry(container, ip)
      updated.push(`${container} → ${ip}`)
    }
  }

  // Remove duplicate lines
  runCmd(`sudo awk '!seen[$0]++' /etc/hosts > /tmp/hosts.clean && sudo cp /tmp/hosts.clean /etc/hosts`)

  console.log('[INFO] /etc/hosts refreshed:', updated.join(', '))
  return { updated }
}

// ── Phase 3: Docker containers start karo ─────────────────────
function startDockerContainers(buyerId, peerPort, couchPort) {
  const buyerDomain  = `${buyerId}.internal`
  const templateFile = path.join(ROOT_DIR, 'network/templates/docker-compose-buyer.template.yaml')
  const composeFile  = path.join(DOCKER_DIR, `docker-compose-${buyerId}.yaml`)
  const buyerMsp     = buyerId.charAt(0).toUpperCase() + buyerId.slice(1) + 'MSP'

  // Already running?
  const running = runCmd(`docker ps --format '{{.Names}}' | grep "peer0.${buyerDomain}"`)
  if (running.ok && running.out) {
    return { skipped: true, message: 'Containers already running' }
  }

  // Template se compose file generate karo
  if (!fs.existsSync(templateFile)) {
    throw new Error(`Template not found: ${templateFile}`)
  }

  // // Next available ops port find karo
  // let opsPort = 17062
  // const { execSync: execS } = require('child_process')
  // while (true) {
  //   try {
  //     const out = execS(`docker ps --format '{{.Ports}}' 2>/dev/null | grep "0.0.0.0:${opsPort}->"`, { encoding: 'utf8' })
  //     if (!out.trim()) break
  //     opsPort++
  //   } catch { break }
  // }

  // Next available ops port find karo
  let opsPort = 17062
  try {
    const { execSync: execS } = require('child_process')
    while (true) {
      try {
        execS(`docker ps --format '{{.Ports}}' | grep -q "0.0.0.0:${opsPort}->"`, { stdio: 'pipe' })
        opsPort++
      } catch { break }
    }
  } catch {}

  let template = fs.readFileSync(templateFile, 'utf8')
  template = template
    .replace(/\{\{BUYER_ID\}\}/g,     buyerId)
    .replace(/\{\{BUYER_DOMAIN\}\}/g, buyerDomain)
    .replace(/\{\{PEER_PORT\}\}/g,    peerPort)
    .replace(/\{\{COUCH_PORT\}\}/g,   couchPort)
    .replace(/\{\{BUYER_MSP\}\}/g,    buyerMsp)
    .replace(/\{\{OPS_PORT\}\}/g,     String(opsPort))
    .replace(/\{\{OPS_PORT\}\}/g,     String(opsPort))

  fs.writeFileSync(composeFile, template)

  // Docker compose up
  const r = runCmd(
    `docker compose --env-file "${ENV_FILE}" -f "${composeFile}" up -d`,
    { cwd: ROOT_DIR }
  )
  if (!r.ok) throw new Error(`Docker start failed:\n${r.err}`)

  // CouchDB healthy hone ka wait
  let waited = 0
  while (waited < 60) {
    const health = runCmd(
      `docker inspect --format='{{.State.Health.Status}}' couchdb0.${buyerDomain} 2>/dev/null`
    )
    if (health.out === 'healthy') break
    execSync('sleep 3')
    waited += 3
  }

  return { skipped: false, message: `Containers started on peer:${peerPort} couch:${couchPort}` }
}

// ── Phase 4: Channel setup karo (script se) ───────────────────
function setupChannel(buyerId, peerPort) {
  const buyerMsp = buyerId.charAt(0).toUpperCase() + buyerId.slice(1) + 'MSP'

  const result = runScript([
    '-c',
    `
      source "${SCRIPTS_DIR}/lib/utils.sh"
      source "${SCRIPTS_DIR}/lib/channel.sh"
      setup_buyer_channel "${ROOT_DIR}" "${buyerId}" "${buyerMsp}" "${peerPort}"
    `
  ])

  if (!result.ok) {
    throw new Error(`Channel setup failed:\n${result.err}\n${result.out}`)
  }

  return { skipped: false, message: `Channel ch-rgl-${buyerId} ready` }
}

// ── MAIN: Buyer onboard karo ──────────────────────────────────
async function onboardBuyer(buyerId, buyerName) {
  // Validate
  validateBuyerInput(buyerId, buyerName)

  // Duplicate check
  if (buyerExists(buyerId)) {
    throw new Error(`Buyer '${buyerId}' already exists`)
  }

  // Network running check
  const networkCheck = runCmd(`docker ps --format '{{.Names}}' | grep "orderer0.rgl-network.internal"`)
  if (!networkCheck.ok || !networkCheck.out) {
    throw new Error('RGL Network is not running! Run: make start')
  }

  // Ports assign karo
  const { peerPort, couchPort, caPort } = getNextPorts()

  const steps = {}

  // Phase 1: Hosts (placeholder — real IPs baad mein set honge)
  console.log(`[INFO] Phase 1: Updating /etc/hosts (placeholders)...`)
  steps.hosts = updateHosts(buyerId)

  // Phase 2: Crypto
  console.log(`[INFO] Phase 2: Generating crypto for ${buyerId}...`)
  steps.crypto = generateCrypto(buyerId, buyerName)

  // Phase 3: Docker
  console.log(`[INFO] Phase 3: Starting Docker containers...`)
  steps.docker = startDockerContainers(buyerId, peerPort, couchPort)

  // Phase 3b: /etc/hosts refresh with real Docker IPs
  console.log(`[INFO] Phase 3b: Refreshing /etc/hosts with Docker IPs...`)
  steps.hosts = refreshHosts(buyerId)

  // Phase 4: Channel
  console.log(`[INFO] Phase 4: Setting up channel...`)
  steps.channel = setupChannel(buyerId, peerPort)

  // Phase 5: Registry
  console.log(`[INFO] Phase 5: Saving to buyers.json...`)
  saveBuyer(buyerId, buyerName, peerPort, couchPort, caPort)
  steps.registry = { message: 'Saved to buyers.json' }

  return {
    buyerId,
    buyerName,
    mspId     : buyerId.charAt(0).toUpperCase() + buyerId.slice(1) + 'MSP',
    channel   : `ch-rgl-${buyerId}`,
    peerPort,
    couchPort,
    steps
  }
}

module.exports = { onboardBuyer, listBuyers: readBuyers, buyerExists }