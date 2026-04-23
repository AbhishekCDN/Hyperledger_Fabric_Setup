// 'use strict'

// const { getBuyerConfig, BUYERS_JSON } = require('../config/fabric.config')
// const { createIdentity }              = require('./identity.service')
// const { onboardBuyer }                = require('../fabric/buyer-onboard')
// const fs                              = require('fs')

// // Sab buyers list karo
// function listBuyers() {
//   const data = JSON.parse(fs.readFileSync(BUYERS_JSON, 'utf8'))
//   return data.buyers
// }

// // Ek buyer ka config lo
// function getBuyer(buyerId) {
//   const buyers = listBuyers()
//   console.log("--------",buyers)
//   const buyer  = buyers.find(b => b.id === buyerId)
//   if (!buyer) throw new Error(`Buyer not found: ${buyerId}`)
//   return buyer
// }

// // Buyer ke liye identity banao
// async function enrollBuyerUser(buyerId, username) {
//   const config = getBuyerConfig(buyerId)
//   const userId = `${username}@${config.domain}`
//   return await createIdentity(userId, config.mspId)
// }

// // Naya buyer onboard karo (script jaisa)
// async function createBuyer(buyerId, buyerName) {
//   return await onboardBuyer(buyerId, buyerName)
// }

// module.exports = { listBuyers, getBuyer, enrollBuyerUser, createBuyer }




'use strict'

const { getBuyerConfig, BUYERS_JSON } = require('../config/fabric.config')
const { createIdentity }              = require('./identity.service')
const { onboardBuyer }                = require('../fabric/buyer-onboard')
const { addOrgToChannel }             = require('../fabric/add-org-to-channel')
const fs                              = require('fs')

// Sab buyers list karo
function listBuyers() {
    const data = JSON.parse(fs.readFileSync(BUYERS_JSON, 'utf8'))
    return data.buyers
}

// Ek buyer ka config lo
function getBuyer(buyerId) {
    const buyers = listBuyers()
    const buyer  = buyers.find(b => b.id === buyerId)
    if (!buyer) throw new Error(`Buyer not found: ${buyerId}`)
    return buyer
}

// Buyer ke liye identity banao
async function enrollBuyerUser(buyerId, username) {
    const config = getBuyerConfig(buyerId)
    const userId = `${username}@${config.domain}`
    return await createIdentity(userId, config.mspId)
}

// Naya buyer onboard karo
async function createBuyer(buyerId, buyerName) {
    return await onboardBuyer(buyerId, buyerName)
}

// Existing buyer ko existing channel mein add karo
// e.g. buyer2 ko ch-rgl-buyer1 mein add karo
async function addBuyerToChannel(channelName, buyerId) {
    // Buyer exist karta hai?
    const buyer = getBuyer(buyerId)
    if (!buyer) throw new Error(`Buyer '${buyerId}' not found in registry`)

    return await addOrgToChannel(channelName, buyerId)
}

module.exports = { listBuyers, getBuyer, enrollBuyerUser, createBuyer, addBuyerToChannel }