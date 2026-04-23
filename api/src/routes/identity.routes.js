// 'use strict'

// const express = require('express')
// const router  = express.Router()
// const db      = require('../db.js')
// const { auth } = require('./admin.routes.js')
// const { createIdentity, getIdentityByLabel } = require('../services/identity.service')

// // GET /api/identities → DB se sab users
// router.get('/', auth, (req, res, next) => {
//   try {
//     const users = db.getAllUsers()
//     res.json({ success: true, users })
//   } catch (err) { next(err) }
// })

// // POST /api/identities → register + enroll + DB save
// router.post('/', auth, async (req, res, next) => {
//   try {
//     const { userId, mspId, orgId, role } = req.body
//     if (!userId) return res.status(400).json({ error: 'userId is required' })

//     // Fabric pe enroll karo
//     const result = await createIdentity(userId, mspId)

//     // DB mein save karo
//     db.insertUser(userId, mspId || '', orgId || '', role || 'client')

//     res.json({ success: true, data: result })
//   } catch (err) { next(err) }
// })

// // GET /api/identities/:label → wallet se
// router.get('/:label', auth, async (req, res, next) => {
//   try {
//     const identity = await getIdentityByLabel(req.params.label)
//     res.json({ success: true, data: identity })
//   } catch (err) { next(err) }
// })

// // DELETE /api/identities/:id → DB se delete
// router.delete('/:id', auth, (req, res, next) => {
//   try {
//     db.deleteUser(req.params.id)
//     res.json({ success: true })
//   } catch (err) { next(err) }
// })

// module.exports = router

'use strict'

const express = require('express')
const router  = express.Router()
const db      = require('../db.js')
const { auth } = require('./admin.routes.js')
const { createIdentity, getIdentityByLabel } = require('../services/identity.service')

// GET /api/identities → DB se sab users
router.get('/', auth, (req, res, next) => {
  try {
    const users = db.getAllUsers()
    res.json({ success: true, users })
  } catch (err) { next(err) }
})

// POST /api/identities → Intermediate CA pe register + enroll + DB save
// Body: { userId, buyerId, mspId?, orgId?, role? }
router.post('/', auth, async (req, res, next) => {
  try {
    const { userId, buyerId, mspId, orgId, role } = req.body

    if (!userId)   return res.status(400).json({ error: 'userId is required' })
    if (!buyerId)  return res.status(400).json({ error: 'buyerId is required — which org?' })

    console.log(`[API] Enrolling user: ${userId} for org: ${buyerId}`)

    // Fabric Intermediate CA pe register + enroll
    const result = await createIdentity(userId, mspId, buyerId)

    // DB mein save karo
    db.insertUser(
      result.identity || userId,
      result.mspId    || mspId || '',
      orgId || buyerId,
      role  || 'client'
    )

    res.json({
      success  : true,
      data     : {
        identity : result.identity,
        mspId    : result.mspId,
        buyerId,
        secret   : result.secret,
      }
    })
  } catch (err) { next(err) }
})

// GET /api/identities/:label → wallet se ek identity
router.get('/:label', auth, async (req, res, next) => {
  try {
    const identity = await getIdentityByLabel(req.params.label)
    res.json({ success: true, data: identity })
  } catch (err) { next(err) }
})

// DELETE /api/identities/:id → DB se remove
router.delete('/:id', auth, (req, res, next) => {
  try {
    db.deleteUser(req.params.id)
    res.json({ success: true })
  } catch (err) { next(err) }
})

module.exports = router