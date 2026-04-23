'use strict'
const router = require('express').Router()
const { invoke, query } = require('../services/transaction.service')

// POST /api/transactions/invoke
router.post('/invoke', async (req, res, next) => {
    try {
        const { buyerId, userName, chaincode, fn, args } = req.body
        if (!buyerId || !chaincode || !fn)
            return res.status(400).json({ success: false, error: 'buyerId, chaincode, fn required' })
        const result = await invoke({ buyerId, userName, chaincode, fn, args })
        res.json({ success: true, data: result })
    } catch (e) { next(e) }
})

// POST /api/transactions/query
router.post('/query', async (req, res, next) => {
    try {
        const { buyerId, userName, chaincode, fn, args } = req.body
        if (!buyerId || !chaincode || !fn)
            return res.status(400).json({ success: false, error: 'buyerId, chaincode, fn required' })
        const result = await query({ buyerId, userName, chaincode, fn, args })
        res.json({ success: true, data: result })
    } catch (e) { next(e) }
})

module.exports = router