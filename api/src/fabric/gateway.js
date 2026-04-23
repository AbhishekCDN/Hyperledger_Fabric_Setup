'use strict'


const path = require('path')
const { connect, hash, signers } = require('@hyperledger/fabric-gateway')
const grpc              = require('@grpc/grpc-js')
const crypto            = require('crypto')
const fs                = require('fs')
const { getIdentity }   = require('./wallet')
const { RGL, getBuyerConfig } = require('../config/fabric.config')
const ROOT_DIR = process.env.FABRIC_PROJECT_ROOT || path.resolve(__dirname, '../../..')

const CRYPTO_DIR = path.join(ROOT_DIR, 'network/crypto-material')

const grpcClientCache = new Map()

function getPeerConfig(orgId) {
    if (orgId === 'rgl') {
        return {
            peerEndpoint  : RGL.peerEndpoint,
            peerTlsCert   : RGL.peerTlsCert,
            clientTlsCert : RGL.clientTlsCert,
            clientTlsKey  : RGL.clientTlsKey,
            mspId         : RGL.mspId,
            domain        : RGL.domain,
        }
    }
    const cfg = getBuyerConfig(orgId)
    return {
        peerEndpoint  : cfg.peerEndpoint,
        peerTlsCert   : cfg.peerTlsCert,
        clientTlsCert : cfg.clientTlsCert,
        clientTlsKey  : cfg.clientTlsKey,
        mspId         : cfg.mspId,
        domain        : cfg.domain,
    }
}

function resolveWalletLabel(userId, orgId) {
    if (userId.includes('@')) return userId
    const domain = orgId === 'rgl' ? RGL.domain : `${orgId}.internal`
    return `${userId}@${domain}`
}

function loadIdentityFromWallet(walletLabel) {
    const identity = getIdentity(walletLabel)
    if (!identity) throw new Error(
        `Identity not found in wallet: "${walletLabel}"\n` +
        `Register the user first via /api/identities`
    )
    return identity
}

function createGrpcClient(peerEndpoint, tlsCertPath, clientCertPath, clientKeyPath) {
    if (grpcClientCache.has(peerEndpoint)) return grpcClientCache.get(peerEndpoint)

    if (!fs.existsSync(tlsCertPath))
        throw new Error(`Peer TLS cert not found: ${tlsCertPath}`)

    // hostname for ssl override (localhost:14051 → localhost)
    const targetHostname = peerEndpoint.split(':')[0]

    let sslCredentials
    if (clientCertPath && clientKeyPath &&
        fs.existsSync(clientCertPath) && fs.existsSync(clientKeyPath)) {
        sslCredentials = grpc.credentials.createSsl(
            fs.readFileSync(tlsCertPath),
            fs.readFileSync(clientKeyPath),
            fs.readFileSync(clientCertPath)
        )
        console.log(`[GW] mTLS enabled for ${peerEndpoint}`)
    } else {
        sslCredentials = grpc.credentials.createSsl(fs.readFileSync(tlsCertPath))
        console.log(`[GW] One-way TLS for ${peerEndpoint} (client cert not found)`)
    }

    const client = new grpc.Client(peerEndpoint, sslCredentials, {
        'grpc.keepalive_time_ms'              : 120000,
        'grpc.http2.min_time_between_pings_ms': 120000,
        'grpc.keepalive_timeout_ms'           : 20000,
        'grpc.http2.max_pings_without_data'   : 0,
        'grpc.keepalive_permit_without_calls' : 1,
        'grpc.ssl_target_name_override'       : targetHostname,
    })

    grpcClientCache.set(peerEndpoint, client)
    return client
}

function buildGateway(grpcClient, identity) {
    const privateKey = crypto.createPrivateKey(identity.privateKey)
    return connect({
        client  : grpcClient,
        identity: {
            mspId      : identity.mspId,
            credentials: Buffer.from(identity.certificate),
        },
        signer  : signers.newPrivateKeySigner(privateKey),
        hash    : hash.sha256,
        evaluateOptions    : () => ({ deadline: Date.now() + 15000 }),
        endorseOptions     : () => ({ deadline: Date.now() + 60000 }),
        submitOptions      : () => ({ deadline: Date.now() + 60000 }),
        commitStatusOptions: () => ({ deadline: Date.now() + 60000 }),
    })
}

async function getContract(channelName, chaincodeName, caller) {
    const { userId, orgId } = caller
    if (!userId) throw new Error('getContract: userId required')
    if (!orgId)  throw new Error('getContract: orgId required')

    const walletLabel = resolveWalletLabel(userId, orgId)
    const identity    = loadIdentityFromWallet(walletLabel)
    const peerCfg     = getPeerConfig(orgId)

    const grpcClient = createGrpcClient(
        peerCfg.peerEndpoint,
        peerCfg.peerTlsCert,
        peerCfg.clientTlsCert,
        peerCfg.clientTlsKey
    )
    const gateway  = buildGateway(grpcClient, identity)
    const contract = gateway.getNetwork(channelName).getContract(chaincodeName)

    console.log(`[GW] Connected: ${walletLabel} → ${peerCfg.peerEndpoint} | ${channelName}/${chaincodeName}`)
    return { contract, gateway, close: () => gateway.close() }
}

async function getContractMulti(channelName, chaincodeName, caller, extraEndorserOrgId) {
    const { userId, orgId } = caller
    if (!userId)             throw new Error('userId required')
    if (!orgId)              throw new Error('orgId required')
    if (!extraEndorserOrgId) throw new Error('extraEndorserOrgId required')

    const walletLabel  = resolveWalletLabel(userId, orgId)
    const identity     = loadIdentityFromWallet(walletLabel)
    const peerCfg      = getPeerConfig(orgId)
    const extraPeerCfg = getPeerConfig(extraEndorserOrgId)

    const grpcClient = createGrpcClient(
        peerCfg.peerEndpoint,
        peerCfg.peerTlsCert,
        peerCfg.clientTlsCert,
        peerCfg.clientTlsKey
    )
    const gateway  = buildGateway(grpcClient, identity)
    const contract = gateway.getNetwork(channelName).getContract(chaincodeName)

    createGrpcClient(
        extraPeerCfg.peerEndpoint,
        extraPeerCfg.peerTlsCert,
        extraPeerCfg.clientTlsCert,
        extraPeerCfg.clientTlsKey
    )

    console.log(`[GW-Multi] ${walletLabel} → ${peerCfg.peerEndpoint} + ${extraPeerCfg.peerEndpoint}`)

    return {
        contract,
        gateway,
        endorsingPeers : [extraPeerCfg.peerEndpoint],
        close          : () => gateway.close(),
    }
}

async function submitTransaction({ identityLabel, buyerId, channelName, chaincode, fn, args }) {
    const { contract, close } = await getContract(channelName, chaincode, {
        userId: identityLabel,
        orgId : buyerId,
    })
    try {
        const result = await contract.submitTransaction(fn, ...args.map(String))
        return result && result.length ? JSON.parse(result.toString()) : null
    } finally {
        close()
    }
}

async function evaluateTransaction({ identityLabel, buyerId, channelName, chaincode, fn, args }) {
    const { contract, close } = await getContract(channelName, chaincode, {
        userId: identityLabel,
        orgId : buyerId,
    })
    try {
        const result = await contract.evaluateTransaction(fn, ...args.map(String))
        return result && result.length ? JSON.parse(result.toString()) : null
    } finally {
        close()
    }
}

function clearGrpcCache() {
    for (const c of grpcClientCache.values()) { try { c.close() } catch (_) {} }
    grpcClientCache.clear()
}



function newGrpcConnection(tlsCertPath, peerEndpoint, peerHostAlias) {
    const tlsRootCert = fs.readFileSync(tlsCertPath)
    const tlsCredentials = grpc.credentials.createSsl(tlsRootCert)

    return new grpc.Client(peerEndpoint, tlsCredentials, {
        'grpc.ssl_target_name_override': peerHostAlias,
    })
}

function newIdentity(certPath, mspId) {
    return {
        mspId,
        credentials: fs.readFileSync(certPath),
    }
}


function newSigner(keyDir) {
    const files = fs.readdirSync(keyDir)

    const keyFile = files.find(f => f.endsWith('_sk') || f.endsWith('.pem'))

    if (!keyFile) {
        throw new Error(`No private key found in ${keyDir}`)
    }

    const keyPath = path.join(keyDir, keyFile)

    const privateKeyPem = fs.readFileSync(keyPath)

    // 👇 IMPORTANT: parse key
    const privateKey = crypto.createPrivateKey(privateKeyPem)

    return signers.newPrivateKeySigner(privateKey)
}

async function getGateway({
    mspId,
    certPath,
    keyDir,
    tlsCertPath,
    peerEndpoint,
    peerHostAlias,
}) {
    const client = newGrpcConnection(tlsCertPath, peerEndpoint, peerHostAlias)

    const gateway = connect({
        client,
        identity: newIdentity(certPath, mspId),
        signer: newSigner(keyDir),
    })

    return gateway
}

function ensureExists(p, label) {
    if (!fs.existsSync(p)) {
        throw new Error(`${label} not found at path: ${p}`)
    }
}

function getUserPaths(orgDomain, userId) {
    const base = path.join(
        CRYPTO_DIR,
        `peerOrganizations/${orgDomain}/users/${userId}@${orgDomain}/msp`
    )

    const signcertsDir = path.join(base, 'signcerts')
    const keyDir       = path.join(base, 'keystore')

    ensureExists(signcertsDir, 'signcerts dir')
    ensureExists(keyDir, 'keystore dir')

    // 👇 yaha magic ho raha hai
    const files = fs.readdirSync(signcertsDir)
    const certFile = files.find(f => f.endsWith('.pem'))

    if (!certFile) {
        throw new Error(`No cert found in ${signcertsDir}`)
    }

    const certPath = path.join(signcertsDir, certFile)

    return { certPath, keyDir }
}

function getPeerTlsPath(orgDomain) {
    const tlsPath = path.join(
        CRYPTO_DIR,
        `peerOrganizations/${orgDomain}/peers/peer0.${orgDomain}/tls/ca.crt`
    )

    ensureExists(tlsPath, 'Peer TLS cert')
    return tlsPath
}

// ─────────────────────────────────────────────────────────────
// RGL Gateway Config
// ─────────────────────────────────────────────────────────────

function getRGLGatewayConfig(userId = 'Admin') {
    const domain = 'rgl.internal'

    const { certPath, keyDir } = getUserPaths(domain, userId)

    return {
        mspId: 'RGLMSP',
        certPath,
        keyDir,
        tlsCertPath: getPeerTlsPath(domain),
        peerEndpoint: RGL.peerEndpoint,          // already defined in config
        peerHostAlias: `peer0.${domain}`,
    }
}

// ─────────────────────────────────────────────────────────────
// Buyer Gateway Config
// ─────────────────────────────────────────────────────────────

function getBuyerGatewayConfig(buyerId, userId) {
    if (!buyerId) throw new Error('buyerId required')
    if (!userId)  throw new Error('callerUserId required')

    const cfg    = getBuyerConfig(buyerId)
    const domain = `${buyerId}.internal`

    const { certPath, keyDir } = getUserPaths(domain, userId)

    return {
        mspId: cfg.mspId,
        certPath,
        keyDir,
        tlsCertPath: getPeerTlsPath(domain),
        peerEndpoint: cfg.peerEndpoint,
        peerHostAlias: `peer0.${domain}`,
    }
}



process.on('SIGINT',  () => { clearGrpcCache(); process.exit(0) })
process.on('SIGTERM', () => { clearGrpcCache(); process.exit(0) })

module.exports = { getContract, getContractMulti, clearGrpcCache, submitTransaction, evaluateTransaction, getGateway ,getRGLGatewayConfig,getBuyerGatewayConfig }
