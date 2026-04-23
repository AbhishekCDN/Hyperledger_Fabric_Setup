'use strict'

const Database = require('better-sqlite3');
const path     = require('path');
const bcrypt   = require('bcryptjs');

const db = new Database(path.join(__dirname, '..', 'fabric-admin.db'));
db.pragma('journal_mode = WAL');

// ── Tables ────────────────────────────────────────────────
db.exec(`
  CREATE TABLE IF NOT EXISTS admin (
    id       INTEGER PRIMARY KEY,
    username TEXT    UNIQUE NOT NULL,
    password TEXT    NOT NULL,
    created  TEXT    DEFAULT (datetime('now'))
  );

  CREATE TABLE IF NOT EXISTS orgs (
    id         INTEGER PRIMARY KEY AUTOINCREMENT,
    buyer_id   TEXT    UNIQUE NOT NULL,
    buyer_name TEXT    NOT NULL,
    status     TEXT    DEFAULT 'active',
    channel    TEXT,
    enrolled   TEXT    DEFAULT (datetime('now'))
  );

  CREATE TABLE IF NOT EXISTS users (
    id       INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id  TEXT    NOT NULL,
    msp_id   TEXT,
    org_id   TEXT,
    role     TEXT    DEFAULT 'client',
    status   TEXT    DEFAULT 'active',
    created  TEXT    DEFAULT (datetime('now'))
  );

  CREATE TABLE IF NOT EXISTS chaincodes (
    id       INTEGER PRIMARY KEY AUTOINCREMENT,
    name     TEXT    NOT NULL,
    version  TEXT    NOT NULL,
    channel  TEXT    NOT NULL,
    language TEXT    DEFAULT 'javascript',
    status   TEXT    DEFAULT 'deployed',
    deployed TEXT    DEFAULT (datetime('now'))
  );
`);

// ── Seed default admin ────────────────────────────────────
const adminExists = db.prepare('SELECT id FROM admin WHERE username = ?').get('admin');
if (!adminExists) {
  const hash = bcrypt.hashSync('admin123', 10);
  db.prepare('INSERT INTO admin (username, password) VALUES (?, ?)').run('admin', hash);
  console.log('✓ Default admin created  →  username: admin | password: admin123');
}

// ── Admin helpers ─────────────────────────────────────────
const getAdmin = (username) =>
  db.prepare('SELECT * FROM admin WHERE username = ?').get(username);

const updatePassword = (id, hash) =>
  db.prepare('UPDATE admin SET password = ? WHERE id = ?').run(hash, id);

// ── Org helpers ───────────────────────────────────────────
const getAllOrgs = () =>
  db.prepare('SELECT * FROM orgs ORDER BY enrolled DESC').all();

const getOrg = (buyerId) =>
  db.prepare('SELECT * FROM orgs WHERE buyer_id = ?').get(buyerId);

const orgExists = (buyerId) =>
  !!db.prepare('SELECT id FROM orgs WHERE buyer_id = ?').get(buyerId);

const insertOrg = (buyerId, buyerName, channel) =>
  db.prepare('INSERT INTO orgs (buyer_id, buyer_name, channel) VALUES (?, ?, ?)')
    .run(buyerId, buyerName, channel);

const deleteOrg = (id) =>
  db.prepare('DELETE FROM orgs WHERE id = ?').run(id);

const orgStats = () =>
  db.prepare('SELECT COUNT(*) as c FROM orgs').get().c;

// ── User helpers ──────────────────────────────────────────
const getAllUsers = () =>
  db.prepare('SELECT * FROM users ORDER BY created DESC').all();

const insertUser = (userId, mspId, orgId, role) =>
  db.prepare('INSERT INTO users (user_id, msp_id, org_id, role) VALUES (?, ?, ?, ?)')
    .run(userId, mspId || '', orgId || '', role || 'client');

const deleteUser = (id) =>
  db.prepare('DELETE FROM users WHERE id = ?').run(id);

const userStats = () =>
  db.prepare('SELECT COUNT(*) as c FROM users').get().c;

// ── Chaincode helpers ─────────────────────────────────────
const getAllChaincodes = () =>
  db.prepare('SELECT * FROM chaincodes ORDER BY deployed DESC').all();

const insertChaincode = (name, version, channel, language) =>
  db.prepare('INSERT INTO chaincodes (name, version, channel, language) VALUES (?, ?, ?, ?)')
    .run(name, version, channel, language || 'javascript');

const deleteChaincode = (id) =>
  db.prepare('DELETE FROM chaincodes WHERE id = ?').run(id);

const chaincodeStats = () =>
  db.prepare('SELECT COUNT(*) as c FROM chaincodes').get().c;

// ── Recent activity ───────────────────────────────────────
const recentOrgs = (limit = 5) =>
  db.prepare('SELECT * FROM orgs ORDER BY enrolled DESC LIMIT ?').all(limit);

console.log('✓ SQLite ready — fabric-admin.db');

module.exports = {
  // admin
  getAdmin, updatePassword,
  // orgs
  getAllOrgs, getOrg, orgExists, insertOrg, deleteOrg, orgStats, recentOrgs,
  // users
  getAllUsers, insertUser, deleteUser, userStats,
  // chaincodes
  getAllChaincodes, insertChaincode, deleteChaincode, chaincodeStats,
};