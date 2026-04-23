'use strict'

const express = require('express')
const router  = express.Router()
const bcrypt  = require('bcryptjs')
const jwt     = require('jsonwebtoken')
const db      = require('../db.js')

const JWT_SECRET = process.env.JWT_SECRET || 'fabric-admin-secret-2024'

// ── Auth Middleware ───────────────────────────────────────
const auth = (req, res, next) => {
  const token = req.headers.authorization?.split(' ')[1]
  if (!token) return res.status(401).json({ error: 'Login required' })
  try {
    req.admin = jwt.verify(token, JWT_SECRET)
    next()
  } catch {
    res.status(401).json({ error: 'Invalid or expired token' })
  }
}

// POST /api/admin/login
router.post('/login', (req, res) => {
  const { username, password } = req.body
  if (!username || !password)
    return res.status(400).json({ error: 'Username aur password dono chahiye' })

  const admin = db.getAdmin(username)
  if (!admin || !bcrypt.compareSync(password, admin.password))
    return res.status(401).json({ error: 'Galat username ya password' })

  const token = jwt.sign(
    { id: admin.id, username: admin.username },
    JWT_SECRET,
    { expiresIn: '12h' }
  )
  res.json({ success: true, token, username: admin.username })
})

// POST /api/admin/change-password
router.post('/change-password', auth, (req, res) => {
  const { oldPassword, newPassword } = req.body
  if (!oldPassword || !newPassword)
    return res.status(400).json({ error: 'Dono passwords required hain' })
  const admin = db.getAdmin(req.admin.username)
  if (!bcrypt.compareSync(oldPassword, admin.password))
    return res.status(400).json({ error: 'Purana password galat hai' })
  if (newPassword.length < 6)
    return res.status(400).json({ error: 'Kam se kam 6 characters ka ho' })
  const hash = bcrypt.hashSync(newPassword, 10)
  db.updatePassword(admin.id, hash)
  res.json({ success: true, message: 'Password update ho gaya' })
})

// GET /api/admin/dashboard
router.get('/dashboard', auth, (req, res) => {
  res.json({
    success: true,
    stats: {
      orgs:       db.orgStats(),
      users:      db.userStats(),
      chaincodes: db.chaincodeStats(),
      channels:   db.orgStats(),
    },
    recentOrgs: db.recentOrgs(5)
  })
})

// GET /api/admin/me
router.get('/me', auth, (req, res) => {
  res.json({ success: true, username: req.admin.username })
})

module.exports = { router, auth }   // ← app.js match karta hai