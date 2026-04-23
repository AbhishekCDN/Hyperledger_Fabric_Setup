'use strict'

const { submitTransaction, evaluateTransaction } = require('../fabric/gateway')
const { getIdentity, buyerUserLabel }            = require('../fabric/wallet')
const { createIdentity }                         = require('./identity.service')
const { getBuyerConfig }                         = require('../config/fabric.config')

// Identity ensure karo — wallet me nahi hai to enroll karo
async function ensureIdentity(buyerId, username) {
  const cfg   = getBuyerConfig(buyerId)
  const label = buyerUserLabel(buyerId, username)

  const existing = await getIdentity(label)
  if (!existing) {
    console.log(`Identity not in wallet, enrolling: ${label}`)
    await createIdentity(label, cfg.mspId)
  }

  return label
}

// Submit (write) transaction
async function invoke({ buyerId, username, chaincode, fn, args }) {
  if (!buyerId || !chaincode || !fn) {
    throw new Error('buyerId, chaincode, fn are required')
  }

  const identityLabel = await ensureIdentity(buyerId, username || 'User1')
  const cfg           = getBuyerConfig(buyerId)

  return await submitTransaction({
    identityLabel,
    buyerId,
    channelName : cfg.channel,
    chaincode,
    fn,
    args        : args || [],
  })
}

// Evaluate (read) transaction
async function query({ buyerId, username, chaincode, fn, args }) {
  if (!buyerId || !chaincode || !fn) {
    throw new Error('buyerId, chaincode, fn are required')
  }

  const identityLabel = await ensureIdentity(buyerId, username || 'User1')
  const cfg           = getBuyerConfig(buyerId)

  return await evaluateTransaction({
    identityLabel,
    buyerId,
    channelName : cfg.channel,
    chaincode,
    fn,
    args        : args || [],
  })
}

module.exports = { invoke, query }
