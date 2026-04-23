// 'use strict'

// const express = require('express')
// const router  = express.Router()
// const {
//   listBuyers,
//   getBuyer,
//   enrollBuyerUser,
//   createBuyer
// } = require('../services/buyer.service')

// // GET /api/buyers → sab buyers
// router.get('/', (req, res, next) => {
//   try {
//     res.json({ success: true, data: listBuyers() })
//   } catch (err) { next(err) }
// })

// // GET /api/buyers/:buyerId → ek buyer
// router.get('/:buyerId', (req, res, next) => {
//   try {
//     res.json({ success: true, data: getBuyer(req.params.buyerId) })
//   } catch (err) { next(err) }
// })

// // POST /api/buyers → naya buyer onboard karo
// // Body: { "buyerId": "buyer3", "buyerName": "Buyer Three Corp" }
// router.post('/', async (req, res, next) => {
//   try {
//     console.log("Hello");
//     const { buyerId, buyerName } = req.body
//     if (!buyerId)   return res.status(400).json({ error: 'buyerId is required' })
//     if (!buyerName) return res.status(400).json({ error: 'buyerName is required' })

//     console.log(`[API] Onboarding buyer: ${buyerId} - ${buyerName}`)
//     const result = await createBuyer(buyerId, buyerName)
//     res.status(201).json({ success: true, data: result })
//   } catch (err) { next(err) }
// })

// // POST /api/buyers/:buyerId/enroll → buyer user enroll
// router.post('/:buyerId/enroll', async (req, res, next) => {
//   try {
//     const { username } = req.body
//     if (!username) return res.status(400).json({ error: 'username is required' })
//     const result = await enrollBuyerUser(req.params.buyerId, username)
//     res.json({ success: true, data: result })
//   } catch (err) { next(err) }
// })

// module.exports = router


'use strict'

const express = require('express')
const router  = express.Router()
const db      = require('../db.js')
const { auth } = require('./admin.routes')
const {
  listBuyers,
  getBuyer,
  enrollBuyerUser,
  createBuyer,
  addBuyerToChannel
} = require('../services/buyer.service')

// GET /api/buyers
router.get('/', auth, (req, res, next) => {
  try {
    // DB se lo (saved orgs) — fabric se bhi merge kar sakte ho
    const dbOrgs    = db.getAllOrgs()
    const fabricOrgs = listBuyers()           // teri existing service
    res.json({ success: true, data: dbOrgs, fabric: fabricOrgs })
  } catch (err) { next(err) }
})

// GET /api/buyers/:buyerId
router.get('/:buyerId', auth, (req, res, next) => {
  try {
    res.json({ success: true, data: getBuyer(req.params.buyerId) })
  } catch (err) { next(err) }
})

// POST /api/buyers → enroll + DB save
router.post('/', auth, async (req, res, next) => {
  try {
    const { buyerId, buyerName } = req.body
    if (!buyerId)   return res.status(400).json({ error: 'buyerId is required' })
    if (!buyerName) return res.status(400).json({ error: 'buyerName is required' })

    // Duplicate check
    if (db.orgExists(buyerId))
      return res.status(409).json({ error: `Org '${buyerId}' already enrolled` })

    console.log(`[API] Onboarding buyer: ${buyerId} - ${buyerName}`)

    // Teri existing fabric enroll logic
    const result = await createBuyer(buyerId, buyerName)
    console.log(`[API] Buyer onboarded: ${result}`)
    // DB mein save karo
    db.insertOrg(result.buyerId, result.buyerName, result.channel)

    // Admin user bhi save karo
    db.insertUser(buyerId, `${buyerId}MSP`, buyerId, 'admin')

    res.status(201).json({ success: true, data: result })
  } catch (err) { next(err) }
})

// POST /api/buyers/:buyerId/enroll
router.post('/:buyerId/enroll', auth, async (req, res, next) => {
  try {
    const { username } = req.body
    if (!username) return res.status(400).json({ error: 'username is required' })
    const result = await enrollBuyerUser(req.params.buyerId, username)

    // Save enrolled user to DB
    db.insertUser(username, `${req.params.buyerId}MSP`, req.params.buyerId, 'client')

    res.json({ success: true, data: result })
  } catch (err) { next(err) }
})

// DELETE /api/buyers/:id
router.delete('/:id', auth, (req, res, next) => {
  try {
    db.deleteOrg(req.params.id)
    res.json({ success: true })
  } catch (err) { next(err) }
})


router.post('/add-to-channel', async (req, res) => {
    try {
        const { channelName, buyerId } = req.body
        console.log("---------",channelName,buyerId);
        if (!channelName || !buyerId)
            return res.status(400).json({
                error: 'channelName and buyerId required',
                example: {
                    channelName : 'ch-rgl-buyer1',
                    buyerId     : 'buyer2'
                }
            })
 
        console.log(`[API] Adding ${buyerId} to channel ${channelName}`)
        const result = await addBuyerToChannel(channelName, buyerId)
        res.json({ success: true, data: result })
 
    } catch (err) {
        console.error('[API ERROR]', err.message)
        res.status(500).json({ error: err.message })
    }
  })

module.exports = router