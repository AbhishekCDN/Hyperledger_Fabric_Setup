'use strict'

const express = require('express')
const router  = express.Router()
const fs      = require('fs')
const path    = require('path')
const { auth } = require('./admin.routes')

const ROOT_DIR    = path.join(__dirname, '../../../')
const BUYERS_JSON = path.join(ROOT_DIR, 'network/buyers.json')

// ─────────────────────────────────────────────────────────────
// Helper: buyers.json padhke channels banao
// ─────────────────────────────────────────────────────────────
function getChannelsFromBuyers() {
  if (!fs.existsSync(BUYERS_JSON)) return []

  const raw  = fs.readFileSync(BUYERS_JSON, 'utf8').trim()
  if (!raw)  return []

  const data    = JSON.parse(raw)
  const buyers  = data.buyers || []

  return buyers.map(buyer => {
    const buyerMsp = buyer.id.charAt(0).toUpperCase() + buyer.id.slice(1) + 'MSP'
    return {
      name      : buyer.channel || `ch-rgl-${buyer.id}`,
      members   : ['RGLMSP', buyerMsp],
      buyerId   : buyer.id,
      buyerName : buyer.name,
      peerPort  : buyer.peerPort,
      status    : buyer.status || 'active',
      createdAt : buyer.createdAt
    }
  })
}

// ─────────────────────────────────────────────────────────────
// GET /api/channels — sab channels list karo
// Response: { success: true, data: [...channels] }
// ─────────────────────────────────────────────────────────────
router.get('/', auth, (req, res, next) => {
  try {
    const channels = getChannelsFromBuyers()
    res.json({
      success : true,
      count   : channels.length,
      data    : channels
    })
  } catch (err) { next(err) }
})

// ─────────────────────────────────────────────────────────────
// GET /api/channels/:channelName — ek channel ki details
// ─────────────────────────────────────────────────────────────
router.get('/:channelName', auth, (req, res, next) => {
  try {
    const channels = getChannelsFromBuyers()
    const channel  = channels.find(c => c.name === req.params.channelName)

    if (!channel)
      return res.status(404).json({ error: `Channel '${req.params.channelName}' not found` })

    res.json({ success: true, data: channel })
  } catch (err) { next(err) }
})

module.exports = router