'use strict'

const path = require('path')

const ROOT_DIR = process.env.FABRIC_PROJECT_ROOT || path.resolve(__dirname, '../../..')
const CRYPTO_DIR = path.join(ROOT_DIR, 'network/crypto-material')
const BUYERS_JSON = path.join(ROOT_DIR, 'network/buyers.json')

const RGL = {
    mspId        : 'RGLMSP',
    domain       : 'rgl.internal',
    caUrl        : 'https://ca.rgl.internal:7054',
    caHost       : 'ca.rgl.internal',
    caAdmin      : 'rgl-admin',
    caSecret     : 'rgl-admin-secret',
    tlsCert      : path.join(CRYPTO_DIR, 'fabric-ca/rgl/tls-cert.pem'),
    peerEndpoint : 'peer0.rgl.internal:7051',
    peerTlsCert  : path.join(CRYPTO_DIR,
        'peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt'),
    clientTlsCert: path.join(CRYPTO_DIR,
        'peerOrganizations/rgl.internal/users/Admin@rgl.internal/tls/client.crt'),
    clientTlsKey : path.join(CRYPTO_DIR,
        'peerOrganizations/rgl.internal/users/Admin@rgl.internal/tls/client.key'),
}

function getBuyerConfig(buyerId) {
    const domain  = `${buyerId}.internal`
    const orgDir  = path.join(CRYPTO_DIR, `peerOrganizations/${domain}`)
    const peerDir = path.join(orgDir, `peers/peer0.${domain}`)

    const buyers  = require(BUYERS_JSON).buyers
    const buyer   = buyers.find(b => b.id === buyerId)
    if (!buyer) throw new Error(`Buyer not found: ${buyerId}`)

    return {
        buyerId,
        mspId        : `${buyerId.charAt(0).toUpperCase() + buyerId.slice(1)}MSP`,
        domain,
        channel      : buyer.channel,
        peerEndpoint : `peer0.${domain}:7051`,
        peerTlsCert  : path.join(peerDir, 'tls/ca.crt'),
        clientTlsCert: path.join(orgDir, `users/Admin@${domain}/tls/client.crt`),
        clientTlsKey : path.join(orgDir, `users/Admin@${domain}/tls/client.key`),
        orgDir,
        peerDir,
        adminDir     : path.join(orgDir, `users/Admin@${domain}/msp`),
        user1Dir     : path.join(orgDir, `users/User1@${domain}/msp`),
        getUserDir   : (username) =>
            path.join(orgDir, `users/${username}@${domain}/msp`),
    }
}

module.exports = { ROOT_DIR, CRYPTO_DIR, BUYERS_JSON, RGL, getBuyerConfig }
