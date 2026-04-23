// // 'use strict'

// // const express = require('express')
// // const router  = express.Router()
// // const svc     = require('../services/chaincode.service')

// // // ── DEPLOY ────────────────────────────────────────────────────
// // // POST /api/chaincode/deploy
// // // Body: { channelName, buyerId, ccName?, ccVersion?, sequence? }
// // router.post('/deploy', async (req, res, next) => {
// //     try {
// //         const { channelName, buyerId, ccName, ccVersion, sequence } = req.body
// //         if (!channelName) return res.status(400).json({ error: 'channelName required' })
// //         if (!buyerId)     return res.status(400).json({ error: 'buyerId required' })

// //         console.log(`[API] Deploying chaincode on ${channelName} for ${buyerId}`)
// //         const result = await svc.deployChaincode(channelName, buyerId, ccName, ccVersion, sequence)
// //         res.json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // // ── WEAPONS ───────────────────────────────────────────────────
// // // POST /api/chaincode/weapons
// // // Body: { channelName, buyerId, id, name, description, price, quantity }
// // router.post('/weapons', async (req, res, next) => {
// //     console.log("Hello", req.body);
// //     try {
// //         const { channelName, buyerId, id, name, description, price, quantity } = req.body
// //         if (!channelName || !id || !name || !price || !quantity)
// //             return res.status(400).json({ error: 'channelName, id, name, price, quantity required' })

// //         const result = await svc.listWeapon(channelName, buyerId, { id, name, description, price, quantity })
// //         res.status(201).json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // // GET /api/chaincode/weapons?channel=ch-rgl-buyer1&buyerId=buyer1
// // router.get('/weapons', async (req, res, next) => {
// //     try {
// //         const { channel, buyerId } = req.query
// //         if (!channel) return res.status(400).json({ error: 'channel query param required' })

// //         const result = await svc.getAllWeapons(channel, buyerId)
// //         res.json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // // GET /api/chaincode/weapons/:weaponId?channel=ch-rgl-buyer1
// // router.get('/weapons/:weaponId', async (req, res, next) => {
// //     try {
// //         const { channel } = req.query
// //         if (!channel) return res.status(400).json({ error: 'channel query param required' })

// //         const result = await svc.getWeapon(channel, req.params.weaponId)
// //         res.json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // // ── ORDERS ────────────────────────────────────────────────────
// // // POST /api/chaincode/orders
// // // Body: { channelName, buyerId, orderId, weaponId, quantity }
// // router.post('/orders', async (req, res, next) => {
// //     try {
// //         const { channelName, buyerId, orderId, weaponId, quantity } = req.body
// //         if (!channelName || !buyerId || !orderId || !weaponId || !quantity)
// //             return res.status(400).json({ error: 'channelName, buyerId, orderId, weaponId, quantity required' })

// //         const result = await svc.buyWeapon(channelName, buyerId, { orderId, weaponId, quantity })
// //         res.status(201).json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // // GET /api/chaincode/orders?channel=ch-rgl-buyer1&buyerId=buyer1
// // router.get('/orders', async (req, res, next) => {
// //     try {
// //         const { channel, buyerId } = req.query
// //         if (!channel || !buyerId)
// //             return res.status(400).json({ error: 'channel and buyerId required' })

// //         const result = await svc.getAllOrders(channel, buyerId)
// //         res.json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // // GET /api/chaincode/orders/:orderId?channel=ch-rgl-buyer1&buyerId=buyer1
// // router.get('/orders/:orderId', async (req, res, next) => {
// //     try {
// //         const { channel, buyerId } = req.query
// //         if (!channel || !buyerId)
// //             return res.status(400).json({ error: 'channel and buyerId required' })

// //         const result = await svc.getOrder(channel, buyerId, req.params.orderId)
// //         res.json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // // ── APPROVE ORDER ─────────────────────────────────────────────
// // // POST /api/chaincode/orders/:orderId/approve
// // // Body: { channelName, buyerId }
// // router.post('/orders/:orderId/approve', async (req, res, next) => {
// //     try {
// //         const { channelName, buyerId } = req.body
// //         if (!channelName) return res.status(400).json({ error: 'channelName required' })

// //         const result = await svc.approveOrder(channelName, buyerId, req.params.orderId)
// //         res.json({ success: true, data: result })
// //     } catch (err) { next(err) }
// // })

// // module.exports = router


// 'use strict'

// const express = require('express')
// const router  = express.Router()
// const db      = require('../db')                           // SQLite DB
// const { auth } = require('./admin.routes')                // JWT middleware
// const svc     = require('../services/chaincode.service')

// // ── DEPLOY ────────────────────────────────────────────────────
// // POST /api/chaincode/deploy
// // Body: { channelName, buyerId, ccName?, ccVersion?, sequence? }
// router.post('/deploy', auth, async (req, res, next) => {
//     try {
//         const { channelName, buyerId, ccName = 'DefenseTradeCC', ccVersion = '1.0', sequence = 1 } = req.body
//         if (!channelName) return res.status(400).json({ error: 'channelName required' })
//         if (!buyerId)     return res.status(400).json({ error: 'buyerId required' })

//         console.log(`[API] Deploying ${ccName} on ${channelName} for ${buyerId}`)
//         const result = await svc.deployChaincode(channelName, buyerId, ccName, ccVersion, sequence)

//         // DB mein save karo (duplicate check)
//         try { db.insertChaincode(ccName, ccVersion, channelName, 'golang') } catch (_) {}

//         res.json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// // GET /api/chaincode  → DB se deployed list
// router.get('/', auth, (req, res, next) => {
//     try {
//         const chaincodes = db.getAllChaincodes()
//         res.json({ success: true, chaincodes })
//     } catch (err) { next(err) }
// })

// // DELETE /api/chaincode/:id
// router.delete('/:id', auth, (req, res, next) => {
//     try {
//         db.deleteChaincode(req.params.id)
//         res.json({ success: true })
//     } catch (err) { next(err) }
// })

// // ── WEAPONS ───────────────────────────────────────────────────
// // POST /api/chaincode/weapons
// router.post('/weapons', auth, async (req, res, next) => {
//     try {
//         const { channelName, buyerId, id, name, description = '', price, quantity } = req.body
//         if (!channelName || !id || !name || !price || !quantity)
//             return res.status(400).json({ error: 'channelName, id, name, price, quantity required' })

//         const result = await svc.listWeapon(channelName, buyerId, { id, name, description, price, quantity })
//         res.status(201).json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// // GET /api/chaincode/weapons?channel=ch-rgl-buyer1&buyerId=buyer1
// router.get('/weapons', auth, async (req, res, next) => {
//     try {
//         const { channel, buyerId } = req.query
//         if (!channel) return res.status(400).json({ error: 'channel query param required' })

//         const result = await svc.getAllWeapons(channel, buyerId)
//         res.json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// // GET /api/chaincode/weapons/:weaponId?channel=ch-rgl-buyer1
// router.get('/weapons/:weaponId', auth, async (req, res, next) => {
//     try {
//         const { channel } = req.query
//         if (!channel) return res.status(400).json({ error: 'channel query param required' })

//         const result = await svc.getWeapon(channel, req.params.weaponId)
//         res.json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// // ── ORDERS ────────────────────────────────────────────────────
// // POST /api/chaincode/orders
// router.post('/orders', auth, async (req, res, next) => {
//     try {
//         const { channelName, buyerId, orderId, weaponId, quantity } = req.body
//         if (!channelName || !buyerId || !orderId || !weaponId || !quantity)
//             return res.status(400).json({ error: 'channelName, buyerId, orderId, weaponId, quantity required' })

//         const result = await svc.buyWeapon(channelName, buyerId, { orderId, weaponId, quantity })
//         res.status(201).json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// // GET /api/chaincode/orders?channel=ch-rgl-buyer1&buyerId=buyer1
// router.get('/orders', auth, async (req, res, next) => {
//     try {
//         const { channel, buyerId } = req.query
//         if (!channel || !buyerId)
//             return res.status(400).json({ error: 'channel and buyerId required' })

//         const result = await svc.getAllOrders(channel, buyerId)
//         res.json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// // GET /api/chaincode/orders/:orderId?channel=ch-rgl-buyer1&buyerId=buyer1
// router.get('/orders/:orderId', auth, async (req, res, next) => {
//     try {
//         const { channel, buyerId } = req.query
//         if (!channel || !buyerId)
//             return res.status(400).json({ error: 'channel and buyerId required' })

//         const result = await svc.getOrder(channel, buyerId, req.params.orderId)
//         res.json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// // ── APPROVE ORDER ─────────────────────────────────────────────
// // POST /api/chaincode/orders/:orderId/approve
// router.post('/orders/:orderId/approve', auth, async (req, res, next) => {
//     try {
//         const { channelName, buyerId } = req.body
//         if (!channelName) return res.status(400).json({ error: 'channelName required' })

//         const result = await svc.approveOrder(channelName, buyerId, req.params.orderId)
//         res.json({ success: true, data: result })
//     } catch (err) { next(err) }
// })

// module.exports = router


'use strict'

/**
 * src/routes/chaincode.routes.js — PRODUCTION VERSION
 *
 * req.user (JWT se) → service ko callerUserId pass karo
 * Har transaction apni sahi identity se sign hoga.
 */

const express    = require('express')
const router     = express.Router()
const db         = require('../db')
const { auth }   = require('./admin.routes')
const svc        = require('../services/chaincode.service')

// ── DEPLOY ────────────────────────────────────────────────────
// POST /api/chaincode/deploy
// Body: { channelName, buyerId, ccName?, ccVersion?, sequence? }
// Note: Deploy CLI se hota hai — callerUserId irrelevant here
router.post('/deploy', auth, async (req, res, next) => {
    try {
        const {
            channelName,
            buyerId,
            ccName    = 'DefenseTradeCC',
            ccVersion = '1.0',
            sequence  = 1
        } = req.body

        if (!channelName) return res.status(400).json({ error: 'channelName required' })
        if (!buyerId)     return res.status(400).json({ error: 'buyerId required' })

        const result = await svc.deployChaincode(channelName, buyerId, ccName, ccVersion, sequence)

        try { db.insertChaincode(ccName, ccVersion, channelName, 'golang') } catch (_) {}

        res.json({ success: true, data: result })
    } catch (err) { next(err) }
})

// GET /api/chaincode → DB se deployed list
router.get('/', auth, (req, res, next) => {
    try {
        res.json({ success: true, chaincodes: db.getAllChaincodes() })
    } catch (err) { next(err) }
})

// DELETE /api/chaincode/:id
router.delete('/:id', auth, (req, res, next) => {
    try {
        db.deleteChaincode(req.params.id)
        res.json({ success: true })
    } catch (err) { next(err) }
})

// ── WEAPONS ───────────────────────────────────────────────────
// POST /api/chaincode/weapons
// Body: { channelName, buyerId, id, name, description?, price, quantity }
// Caller: RGL Admin (JWT user = dashboard admin)
router.post('/weapons', auth, async (req, res, next) => {
    try {
        const { channelName, buyerId, id, name, description = '', price, quantity } = req.body

        if (!channelName || !id || !name || !price || !quantity)
            return res.status(400).json({ error: 'channelName, id, name, price, quantity required' })

        // RGL Admin se sign hoga — dashboard login = RGL admin
        // req.user.userId = 'admin' (dashboard user), maps to Admin@rgl.internal wallet
        const callerUserId = req.user?.fabricUserId || 'Admin'

        const result = await svc.listWeapon(
            channelName, buyerId,
            { id, name, description, price, quantity },
            callerUserId
        )
        res.status(201).json({ success: true, data: result })
    } catch (err) { next(err) }
})

// GET /api/chaincode/weapons?channel=ch-rgl-buyer1&buyerId=buyer1
router.get('/weapons', auth, async (req, res, next) => {
    try {
        console.log(`[API] Fetching weapons list`)
        const { channel, buyerId } = req.query
        if (!channel) return res.status(400).json({ error: 'channel required' })
        if (!buyerId) return res.status(400).json({ error: 'buyerId required' })

        // Buyer Admin se query karo — buyer peer pe channel hai
        // 'Admin' → bootstrap se wallet mein hoga as Admin@buyerId.internal
        const callerUserId = req.user?.fabricUserId || 'Admin'
        console.log(`[API] Fetching weapons from ${channel} for ${buyerId} as ${callerUserId}`)
        const result = await svc.getAllWeapons(channel, buyerId, callerUserId)
        res.json({ success: true, data: result })
    } catch (err) { next(err) }
})

// GET /api/chaincode/weapons/:weaponId?channel=...
router.get('/weapons/:weaponId', auth, async (req, res, next) => {
    try {
        const { channel } = req.query
        if (!channel) return res.status(400).json({ error: 'channel required' })

        const callerUserId = req.user?.fabricUserId || 'Admin'
        const result = await svc.getWeapon(channel, req.params.weaponId, callerUserId)
        res.json({ success: true, data: result })
    } catch (err) { next(err) }
})

// ── ORDERS ────────────────────────────────────────────────────
// POST /api/chaincode/orders
// Body: { channelName, buyerId, orderId, weaponId, quantity, callerUserId }
// callerUserId = buyer ka registered user (e.g. 'user1')
router.post('/orders', auth, async (req, res, next) => {
    try {
        const { channelName, buyerId, orderId, weaponId, quantity, callerUserId } = req.body

        if (!channelName || !buyerId || !orderId || !weaponId || !quantity)
            return res.status(400).json({ error: 'channelName, buyerId, orderId, weaponId, quantity required' })

        if (!callerUserId)
            return res.status(400).json({
                error: 'callerUserId required — which buyer user is placing this order? (e.g. "user1")'
            })

        // Buyer USER ki identity se sign hoga
        const result = await svc.buyWeapon(
            channelName, buyerId,
            { orderId, weaponId, quantity },
            callerUserId  // → user1@buyer1.internal wallet
        )
        res.status(201).json({ success: true, data: result })
    } catch (err) { next(err) }
})

// GET /api/chaincode/orders?channel=...&buyerId=...&callerUserId=...
router.get('/orders', auth, async (req, res, next) => {
    try {
        const { channel, buyerId, callerUserId } = req.query

        if (!channel || !buyerId)
            return res.status(400).json({ error: 'channel and buyerId required' })

        if (!callerUserId)
            return res.status(400).json({ error: 'callerUserId required (buyer user)' })

        const result = await svc.getAllOrders(channel, buyerId, callerUserId)
        res.json({ success: true, data: result })
    } catch (err) { next(err) }
})

// GET /api/chaincode/orders/:orderId?channel=...&buyerId=...&callerUserId=...
router.get('/orders/:orderId', auth, async (req, res, next) => {
    try {
        const { channel, buyerId, callerUserId } = req.query

        if (!channel || !buyerId || !callerUserId)
            return res.status(400).json({ error: 'channel, buyerId, callerUserId required' })

        const result = await svc.getOrder(channel, buyerId, req.params.orderId, callerUserId)
        res.json({ success: true, data: result })
    } catch (err) { next(err) }
})

// ── APPROVE ORDER (RGL Admin) ────────────────────────────────
// POST /api/chaincode/orders/:orderId/approve
// Body: { channelName, buyerId }
router.post('/orders/:orderId/approve', auth, async (req, res, next) => {
    try {
        const { channelName, buyerId } = req.body

        if (!channelName) return res.status(400).json({ error: 'channelName required' })

        const callerUserId = req.user?.fabricUserId || 'Admin'

        const result = await svc.approveOrder(
            channelName, buyerId,
            req.params.orderId,
            callerUserId
        )
        res.json({ success: true, data: result })
    } catch (err) { next(err) }
})

module.exports = router