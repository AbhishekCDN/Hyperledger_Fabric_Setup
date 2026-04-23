'use strict'

/**
 * src/fabric/wallet.js
 *
 * File-based wallet — certificate + privateKey + mspId JSON files mein store.
 * Gateway.js isko getIdentity() se use karta hai signing ke liye.
 *
 * Wallet folder: <ROOT_DIR>/wallet/
 *   wallet/
 *     Admin@rgl.internal.json
 *     user1@buyer1.internal.json
 *     Admin@buyer1.internal.json
 *     ...
 *
 * JSON format:
 *   { mspId, certificate, privateKey }
 */

const fs   = require('fs')
const path = require('path')
const { ROOT_DIR } = require('../config/fabric.config')

const WALLET_DIR = path.join(ROOT_DIR, 'api', 'wallet')

// Wallet folder banao agar nahi hai
if (!fs.existsSync(WALLET_DIR)) {
    fs.mkdirSync(WALLET_DIR, { recursive: true })
}

// Label → safe filename  (@ aur . ko _ mein)
function labelToFile(label) {
    return path.join(WALLET_DIR, `${label}.json`)
}

// ── Identity save karo ────────────────────────────────────────
function putIdentity(label, certificate, privateKey, mspId) {
    const identity = { mspId, certificate, privateKey }
    fs.writeFileSync(labelToFile(label), JSON.stringify(identity, null, 2), 'utf8')
    console.log(`[Wallet] Saved: ${label} (${mspId})`)
    return identity
}

// ── Identity lo ───────────────────────────────────────────────
function getIdentity(label) {
    const file = labelToFile(label)
    if (!fs.existsSync(file)) return null
    try {
        return JSON.parse(fs.readFileSync(file, 'utf8'))
        // returns: { mspId, certificate, privateKey }
    } catch (e) {
        console.error(`[Wallet] Failed to read ${label}:`, e.message)
        return null
    }
}

// ── Identity exist check ──────────────────────────────────────
function identityExists(label) {
    return fs.existsSync(labelToFile(label))
}

// ── Identity delete karo ──────────────────────────────────────
function deleteIdentity(label) {
    const file = labelToFile(label)
    if (fs.existsSync(file)) {
        fs.unlinkSync(file)
        console.log(`[Wallet] Deleted: ${label}`)
        return true
    }
    return false
}

// ── Sab identities list karo ──────────────────────────────────
function listIdentities() {
    if (!fs.existsSync(WALLET_DIR)) return []
    return fs.readdirSync(WALLET_DIR)
        .filter(f => f.endsWith('.json'))
        .map(f => f.replace('.json', ''))
}

// ── BOOTSTRAP: Admin identities wallet mein load karo ─────────
// Agar wallet empty hai to crypto-material se Admin certs load karo
// Server start pe ek baar call karo
function bootstrapAdminIdentities() {
    const { CRYPTO_DIR, RGL, getBuyerConfig, BUYERS_JSON } = require('../config/fabric.config')

    // RGL Admin
    _loadAdminFromCrypto('Admin', 'rgl', RGL.mspId, RGL.domain, CRYPTO_DIR)

    // Har buyer ka Admin
    try {
        const buyers = JSON.parse(fs.readFileSync(BUYERS_JSON, 'utf8')).buyers || []
        buyers.forEach(b => {
            const cfg = getBuyerConfig(b.id)
            _loadAdminFromCrypto('Admin', b.id, cfg.mspId, cfg.domain, CRYPTO_DIR)
        })
    } catch (e) {
        console.warn('[Wallet] Bootstrap: buyers.json read failed:', e.message)
    }
}

function _loadAdminFromCrypto(userId, orgId, mspId, domain, cryptoDir) {
    const label   = `${userId}@${domain}`
    if (identityExists(label)) return   // Already in wallet

    const adminMsp  = path.join(cryptoDir, `peerOrganizations/${domain}/users/${userId}@${domain}/msp`)
    const signcerts = path.join(adminMsp, 'signcerts')
    const keystore  = path.join(adminMsp, 'keystore')

    if (!fs.existsSync(signcerts) || !fs.existsSync(keystore)) {
        console.warn(`[Wallet] Bootstrap: MSP not found for ${label} — skip`)
        return
    }

    try {
        // cert.pem
        const certFiles = fs.readdirSync(signcerts).filter(f => f.endsWith('.pem'))
        if (!certFiles.length) return
        const certificate = fs.readFileSync(path.join(signcerts, certFiles[0]), 'utf8')

        // private key
        const keyFiles  = fs.readdirSync(keystore).filter(f => f.endsWith('_sk') || f.endsWith('.pem'))
        if (!keyFiles.length) return
        const privateKey = fs.readFileSync(path.join(keystore, keyFiles[0]), 'utf8')

        putIdentity(label, certificate, privateKey, mspId)
        console.log(`[Wallet] Bootstrap loaded: ${label}`)
    } catch (e) {
        console.warn(`[Wallet] Bootstrap failed for ${label}:`, e.message)
    }
}

module.exports = {
    putIdentity,
    getIdentity,
    identityExists,
    deleteIdentity,
    listIdentities,
    bootstrapAdminIdentities,
    WALLET_DIR,
}