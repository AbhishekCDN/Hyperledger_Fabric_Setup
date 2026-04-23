
// // // 'use strict'

// // // const { execSync, spawnSync } = require('child_process')
// // // const path   = require('path')
// // // const fs     = require('fs')
// // // const { ROOT_DIR, CRYPTO_DIR, BUYERS_JSON } = require('../config/fabric.config')

// // // const BIN_DIR    = path.join(ROOT_DIR, 'bin')
// // // const CRYPTO_DIR_PATH = CRYPTO_DIR
// // // const ORDERER_CA = path.join(CRYPTO_DIR,
// // //     'ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem')
// // // const ORDERER_ADDRESS = 'orderer0.rgl-network.internal:7050'

// // // // ── Helper: peer CLI command ──────────────────────────────────
// // // function runPeer(args, env = {}) {
// // //     const result = spawnSync('peer', args, {
// // //         encoding : 'utf8',
// // //         stdio    : ['pipe', 'pipe', 'pipe'],
// // //         env      : {
// // //             ...process.env,
// // //             PATH                 : `${BIN_DIR}:${process.env.PATH}`,
// // //             FABRIC_CFG_PATH      : path.join(ROOT_DIR, 'network/config'),
// // //             CORE_PEER_TLS_ENABLED: 'true',
// // //             ...env
// // //         }
// // //     })

// // //     if (result.status !== 0) {
// // //         const errMsg = result.stderr?.trim() || result.stdout?.trim() || 'peer command failed'
// // //         throw new Error(errMsg)
// // //     }

// // //     return result.stdout?.trim() || ''
// // // }

// // // // ── RGL peer environment ──────────────────────────────────────
// // // function getRGLEnv() {
// // //     return {
// // //         CORE_PEER_LOCALMSPID       : 'RGLMSP',
// // //         CORE_PEER_MSPCONFIGPATH    : path.join(CRYPTO_DIR,
// // //             'peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp'),
// // //         CORE_PEER_ADDRESS          : 'peer0.rgl.internal:7051',
// // //         CORE_PEER_TLS_ROOTCERT_FILE: path.join(CRYPTO_DIR,
// // //             'peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt'),
// // //     }
// // // }

// // // // ── Buyer peer environment ────────────────────────────────────
// // // function getBuyerEnv(buyerId) {
// // //     const data   = JSON.parse(fs.readFileSync(BUYERS_JSON, 'utf8'))
// // //     const buyer  = data.buyers.find(b => b.id === buyerId)
// // //     if (!buyer) throw new Error(`Buyer not found: ${buyerId}`)

// // //     const domain = `${buyerId}.internal`
// // //     const msp    = buyerId.charAt(0).toUpperCase() + buyerId.slice(1) + 'MSP'

// // //     return {
// // //         CORE_PEER_LOCALMSPID       : msp,
// // //         CORE_PEER_MSPCONFIGPATH    : path.join(CRYPTO_DIR,
// // //             `peerOrganizations/${domain}/users/Admin@${domain}/msp`),
// // //         CORE_PEER_ADDRESS          : `peer0.${domain}:${buyer.peerPort}`,
// // //         CORE_PEER_TLS_ROOTCERT_FILE: path.join(CRYPTO_DIR,
// // //             `peerOrganizations/${domain}/peers/peer0.${domain}/tls/ca.crt`),
// // //     }
// // // }

// // // // ── Deploy Chaincode ──────────────────────────────────────────
// // // async function deployChaincode(channelName, buyerId, ccName = 'DefenseTradeCC', ccVersion = '1.0', sequence = 1) {
// // //     const { execSync: exec } = require('child_process')

// // //     const result = exec(
// // //         `${path.join(ROOT_DIR, 'network/scripts/deploy-chaincode.sh')} \
// // //          --channel ${channelName} \
// // //          --buyer-id ${buyerId} \
// // //          --cc-name ${ccName} \
// // //          --cc-version ${ccVersion} \
// // //          --sequence ${sequence}`,
// // //         {
// // //             encoding : 'utf8',
// // //             env      : {
// // //                 ...process.env,
// // //                 PATH            : `${BIN_DIR}:${process.env.PATH}`,
// // //                 FABRIC_CFG_PATH : path.join(ROOT_DIR, 'network/config'),
// // //             },
// // //             stdio: ['pipe', 'pipe', 'pipe']
// // //         }
// // //     )

// // //     return { success: true, output: result }
// // // }

// // // // ── Invoke: ListWeapon ────────────────────────────────────────
// // // async function listWeapon(channelName, buyerId, { id, name, description, price, quantity }) {
// // //     const env = getRGLEnv()   // Sirf RGL list kar sakta hai
// // //     const buyerEnv = getBuyerEnv(buyerId)  // Buyer context

// // //     const args = JSON.stringify([
// // //         id,
// // //         name,
// // //         description,
// // //         price.toString(),
// // //         quantity.toString()
// // //     ])

// // //     console.log("Hellooo-------", env.CORE_PEER_ADDRESS, buyerEnv.CORE_PEER_ADDRESS,env.CORE_PEER_TLS_ROOTCERT_FILE,buyerEnv.CORE_PEER_TLS_ROOTCERT_FILE)

// // //     const output = runPeer([
// // //         'chaincode', 'invoke',
// // //         '-o', ORDERER_ADDRESS,
// // //         '--ordererTLSHostnameOverride', 'orderer0.rgl-network.internal',
// // //         '-C', channelName,
// // //         '-n', 'DefenseTradeCC',
// // //         '--tls', '--cafile', ORDERER_CA,
// // //         '--peerAddresses', env.CORE_PEER_ADDRESS,
// // //         '--tlsRootCertFiles', env.CORE_PEER_TLS_ROOTCERT_FILE,
// // //         '--peerAddresses', buyerEnv.CORE_PEER_ADDRESS,
// // //         '--tlsRootCertFiles', buyerEnv.CORE_PEER_TLS_ROOTCERT_FILE,
// // //         '-c', JSON.stringify({ function: 'DefenseTradeContract:ListWeapon', Args: [id, name, description, price.toString(), quantity.toString()] })
// // //     ], env)

// // //     return { success: true, message: `Weapon ${id} listed`, output }
// // // }

// // // // ── Invoke: BuyWeapon ─────────────────────────────────────────
// // // async function buyWeapon(channelName, buyerId, { orderId, weaponId, quantity }) {
// // //     const buyerEnv = getBuyerEnv(buyerId)  // Buyer context
// // //     const rglEnv   = getRGLEnv()

// // //     const data   = JSON.parse(fs.readFileSync(BUYERS_JSON, 'utf8'))
// // //     const buyer  = data.buyers.find(b => b.id === buyerId)
// // //     const domain = `${buyerId}.internal`

// // //     const output = runPeer([
// // //         'chaincode', 'invoke',
// // //         '-o', ORDERER_ADDRESS,
// // //         '--ordererTLSHostnameOverride', 'orderer0.rgl-network.internal',
// // //         '-C', channelName,
// // //         '-n', 'DefenseTradeCC',
// // //         '--tls', '--cafile', ORDERER_CA,
// // //         // RGL peer bhi endorse kare
// // //         '--peerAddresses', rglEnv.CORE_PEER_ADDRESS,
// // //         '--tlsRootCertFiles', rglEnv.CORE_PEER_TLS_ROOTCERT_FILE,
// // //         // Buyer peer bhi endorse kare
// // //         '--peerAddresses', buyerEnv.CORE_PEER_ADDRESS,
// // //         '--tlsRootCertFiles', buyerEnv.CORE_PEER_TLS_ROOTCERT_FILE,
// // //         '-c', JSON.stringify({
// // //             function: 'DefenseTradeContract:BuyWeapon',
// // //             Args: [orderId, weaponId, quantity.toString()]
// // //         })
// // //     ], buyerEnv)

// // //     return { success: true, message: `Order ${orderId} placed`, output }
// // // }

// // // // ── Invoke: ApproveOrder ──────────────────────────────────────
// // // async function approveOrder(channelName, buyerId, orderId) {
// // //     const env = getRGLEnv()

// // //     const output = runPeer([
// // //         'chaincode', 'invoke',
// // //         '-o', ORDERER_ADDRESS,
// // //         '--ordererTLSHostnameOverride', 'orderer0.rgl-network.internal',
// // //         '-C', channelName,
// // //         '-n', 'DefenseTradeCC',
// // //         '--tls', '--cafile', ORDERER_CA,
// // //         '--peerAddresses', env.CORE_PEER_ADDRESS,
// // //         '--tlsRootCertFiles', env.CORE_PEER_TLS_ROOTCERT_FILE,
// // //         '-c', JSON.stringify({
// // //             function: 'DefenseTradeContract:ApproveOrder',
// // //             Args: [orderId]
// // //         })
// // //     ], env)

// // //     return { success: true, message: `Order ${orderId} approved`, output }
// // // }

// // // // ── Query: GetAllWeapons ──────────────────────────────────────
// // // async function getAllWeapons(channelName, buyerId) {
// // //     const env = getRGLEnv()

// // //     const output = runPeer([
// // //         'chaincode', 'query',
// // //         '-C', channelName,
// // //         '-n', 'DefenseTradeCC',
// // //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetAllWeapons', Args: [] })
// // //     ], env)

// // //     return JSON.parse(output || '[]')
// // // }

// // // // ── Query: GetWeapon ──────────────────────────────────────────
// // // async function getWeapon(channelName, weaponId) {
// // //     const env = getRGLEnv()

// // //     const output = runPeer([
// // //         'chaincode', 'query',
// // //         '-C', channelName,
// // //         '-n', 'DefenseTradeCC',
// // //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetWeapon', Args: [weaponId] })
// // //     ], env)

// // //     return JSON.parse(output)
// // // }

// // // // ── Query: GetAllOrders ───────────────────────────────────────
// // // async function getAllOrders(channelName, buyerId) {
// // //     const env = getBuyerEnv(buyerId)

// // //     const output = runPeer([
// // //         'chaincode', 'query',
// // //         '-C', channelName,
// // //         '-n', 'DefenseTradeCC',
// // //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetAllOrders', Args: [] })
// // //     ], env)

// // //     return JSON.parse(output || '[]')
// // // }

// // // // ── Query: GetOrder ───────────────────────────────────────────
// // // async function getOrder(channelName, buyerId, orderId) {
// // //     const env = getBuyerEnv(buyerId)

// // //     const output = runPeer([
// // //         'chaincode', 'query',
// // //         '-C', channelName,
// // //         '-n', 'DefenseTradeCC',
// // //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetOrder', Args: [orderId] })
// // //     ], env)

// // //     return JSON.parse(output)
// // // }

// // // module.exports = {
// // //     deployChaincode,
// // //     listWeapon,
// // //     buyWeapon,
// // //     approveOrder,
// // //     getAllWeapons,
// // //     getWeapon,
// // //     getAllOrders,
// // //     getOrder
// // // }


// // 'use strict'

// // const { execSync, spawnSync } = require('child_process')
// // const path   = require('path')
// // const fs     = require('fs')
// // const { ROOT_DIR, CRYPTO_DIR, BUYERS_JSON } = require('../config/fabric.config')

// // const BIN_DIR         = path.join(ROOT_DIR, 'bin')
// // const SCRIPTS_DIR     = path.join(ROOT_DIR, 'network/scripts')
// // const ORDERER_CA      = path.join(CRYPTO_DIR,
// //     'ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem')
// // const ORDERER_ADDRESS = 'orderer0.rgl-network.internal:7050'

// // // ── Helper: peer CLI ──────────────────────────────────────────
// // function runPeer(args, env = {}) {
// //     const result = spawnSync('peer', args, {
// //         encoding : 'utf8',
// //         stdio    : ['pipe', 'pipe', 'pipe'],
// //         env      : {
// //             ...process.env,
// //             PATH                 : `${BIN_DIR}:${process.env.PATH}`,
// //             FABRIC_CFG_PATH      : path.join(ROOT_DIR, 'network/config'),
// //             CORE_PEER_TLS_ENABLED: 'true',
// //             ...env
// //         }
// //     })

// //     if (result.status !== 0) {
// //         const errMsg = result.stderr?.trim() || result.stdout?.trim() || 'peer command failed'
// //         throw new Error(errMsg)
// //     }

// //     return result.stdout?.trim() || ''
// // }

// // // ── RGL peer environment ──────────────────────────────────────
// // function getRGLEnv() {
// //     return {
// //         CORE_PEER_LOCALMSPID       : 'RGLMSP',
// //         CORE_PEER_MSPCONFIGPATH    : path.join(CRYPTO_DIR,
// //             'peerOrganizations/rgl.internal/users/Admin@rgl.internal/msp'),
// //         CORE_PEER_ADDRESS          : 'peer0.rgl.internal:7051',
// //         CORE_PEER_TLS_ROOTCERT_FILE: path.join(CRYPTO_DIR,
// //             'peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt'),
// //     }
// // }

// // // ── Buyer peer environment ────────────────────────────────────
// // function getBuyerEnv(buyerId) {
// //     const data  = JSON.parse(fs.readFileSync(BUYERS_JSON, 'utf8'))
// //     const buyer = data.buyers.find(b => b.id === buyerId)
// //     if (!buyer) throw new Error(`Buyer not found in buyers.json: ${buyerId}`)

// //     const domain = `${buyerId}.internal`
// //     const msp    = buyerId.charAt(0).toUpperCase() + buyerId.slice(1) + 'MSP'

// //     return {
// //         CORE_PEER_LOCALMSPID       : msp,
// //         CORE_PEER_MSPCONFIGPATH    : path.join(CRYPTO_DIR,
// //             `peerOrganizations/${domain}/users/Admin@${domain}/msp`),
// //         CORE_PEER_ADDRESS          : `peer0.${domain}:${buyer.peerPort}`,
// //         CORE_PEER_TLS_ROOTCERT_FILE: path.join(CRYPTO_DIR,
// //             `peerOrganizations/${domain}/peers/peer0.${domain}/tls/ca.crt`),
// //     }
// // }

// // // ── Deploy Chaincode (bash script se — buyer.service.js jaisa) ─
// // async function deployChaincode(channelName, buyerId,
// //     ccName    = 'DefenseTradeCC',
// //     ccVersion = '1.0',
// //     sequence  = 1
// // ) {
// //     const scriptPath = path.join(SCRIPTS_DIR, 'deploy-chaincode.sh')

// //     if (!fs.existsSync(scriptPath))
// //         throw new Error(`deploy-chaincode.sh not found: ${scriptPath}`)

// //     // spawnSync use karo — stderr clearly milega
// //     const result = spawnSync('bash', [
// //         scriptPath,
// //         '--channel',    channelName,
// //         '--buyer-id',   buyerId,
// //         '--cc-name',    ccName,
// //         '--cc-version', ccVersion,
// //         '--sequence',   String(sequence),
// //     ], {
// //         encoding : 'utf8',
// //         stdio    : ['pipe', 'pipe', 'pipe'],
// //         env      : {
// //             ...process.env,
// //             PATH            : `${BIN_DIR}:${process.env.PATH}`,
// //             FABRIC_CFG_PATH : path.join(ROOT_DIR, 'network/config'),
// //         }
// //     })

// //     const stdout = result.stdout?.trim() || ''
// //     const stderr = result.stderr?.trim() || ''

// //     console.log('[DEPLOY] stdout:', stdout)
// //     if (stderr) console.log('[DEPLOY] stderr:', stderr)

// //     if (result.status !== 0) {
// //         // Bash script ka last error line sabse useful hota hai
// //         const errLines = (stderr || stdout).split('\n').filter(Boolean)
// //         const lastErr  = errLines.reverse().find(l => l.includes('[ERROR]') || l.includes('Error') || l.includes('error'))
// //         throw new Error(lastErr || stderr || stdout || 'Deploy script failed')
// //     }

// //     return { success: true, output: stdout }
// // }

// // // ── Invoke: ListWeapon ────────────────────────────────────────
// // async function listWeapon(channelName, buyerId, { id, name, description = '', price, quantity }) {
// //     const rglEnv   = getRGLEnv()
// //     const buyerEnv = getBuyerEnv(buyerId)

// //     const output = runPeer([
// //         'chaincode', 'invoke',
// //         '-o', ORDERER_ADDRESS,
// //         '--ordererTLSHostnameOverride', 'orderer0.rgl-network.internal',
// //         '-C', channelName,
// //         '-n', 'DefenseTradeCC',
// //         '--tls', '--cafile', ORDERER_CA,
// //         '--peerAddresses', rglEnv.CORE_PEER_ADDRESS,
// //         '--tlsRootCertFiles', rglEnv.CORE_PEER_TLS_ROOTCERT_FILE,
// //         '--peerAddresses', buyerEnv.CORE_PEER_ADDRESS,
// //         '--tlsRootCertFiles', buyerEnv.CORE_PEER_TLS_ROOTCERT_FILE,
// //         '-c', JSON.stringify({
// //             function : 'DefenseTradeContract:ListWeapon',
// //             Args     : [id, name, description, price.toString(), quantity.toString()]
// //         })
// //     ], rglEnv)

// //     return { success: true, message: `Weapon ${id} listed`, output }
// // }

// // // ── Invoke: BuyWeapon ─────────────────────────────────────────
// // async function buyWeapon(channelName, buyerId, { orderId, weaponId, quantity }) {
// //     const rglEnv   = getRGLEnv()
// //     const buyerEnv = getBuyerEnv(buyerId)

// //     const output = runPeer([
// //         'chaincode', 'invoke',
// //         '-o', ORDERER_ADDRESS,
// //         '--ordererTLSHostnameOverride', 'orderer0.rgl-network.internal',
// //         '-C', channelName,
// //         '-n', 'DefenseTradeCC',
// //         '--tls', '--cafile', ORDERER_CA,
// //         '--peerAddresses', rglEnv.CORE_PEER_ADDRESS,
// //         '--tlsRootCertFiles', rglEnv.CORE_PEER_TLS_ROOTCERT_FILE,
// //         '--peerAddresses', buyerEnv.CORE_PEER_ADDRESS,
// //         '--tlsRootCertFiles', buyerEnv.CORE_PEER_TLS_ROOTCERT_FILE,
// //         '-c', JSON.stringify({
// //             function : 'DefenseTradeContract:BuyWeapon',
// //             Args     : [orderId, weaponId, quantity.toString()]
// //         })
// //     ], buyerEnv)

// //     return { success: true, message: `Order ${orderId} placed`, output }
// // }

// // // ── Invoke: ApproveOrder (RGL only) ──────────────────────────
// // async function approveOrder(channelName, buyerId, orderId) {
// //     const env = getRGLEnv()

// //     const output = runPeer([
// //         'chaincode', 'invoke',
// //         '-o', ORDERER_ADDRESS,
// //         '--ordererTLSHostnameOverride', 'orderer0.rgl-network.internal',
// //         '-C', channelName,
// //         '-n', 'DefenseTradeCC',
// //         '--tls', '--cafile', ORDERER_CA,
// //         '--peerAddresses', env.CORE_PEER_ADDRESS,
// //         '--tlsRootCertFiles', env.CORE_PEER_TLS_ROOTCERT_FILE,
// //         '-c', JSON.stringify({
// //             function : 'DefenseTradeContract:ApproveOrder',
// //             Args     : [orderId]
// //         })
// //     ], env)

// //     return { success: true, message: `Order ${orderId} approved`, output }
// // }

// // // ── Query: GetAllWeapons ──────────────────────────────────────
// // async function getAllWeapons(channelName, buyerId) {
// //     const env = getRGLEnv()

// //     const output = runPeer([
// //         'chaincode', 'query',
// //         '-C', channelName,
// //         '-n', 'DefenseTradeCC',
// //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetAllWeapons', Args: [] })
// //     ], env)

// //     try { return JSON.parse(output || '[]') } catch { return [] }
// // }

// // // ── Query: GetWeapon ──────────────────────────────────────────
// // async function getWeapon(channelName, weaponId) {
// //     const env = getRGLEnv()

// //     const output = runPeer([
// //         'chaincode', 'query',
// //         '-C', channelName,
// //         '-n', 'DefenseTradeCC',
// //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetWeapon', Args: [weaponId] })
// //     ], env)

// //     return JSON.parse(output)
// // }

// // // ── Query: GetAllOrders ───────────────────────────────────────
// // async function getAllOrders(channelName, buyerId) {
// //     const env = getBuyerEnv(buyerId)

// //     const output = runPeer([
// //         'chaincode', 'query',
// //         '-C', channelName,
// //         '-n', 'DefenseTradeCC',
// //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetAllOrders', Args: [] })
// //     ], env)

// //     try { return JSON.parse(output || '[]') } catch { return [] }
// // }

// // // ── Query: GetOrder ───────────────────────────────────────────
// // async function getOrder(channelName, buyerId, orderId) {
// //     const env = getBuyerEnv(buyerId)

// //     const output = runPeer([
// //         'chaincode', 'query',
// //         '-C', channelName,
// //         '-n', 'DefenseTradeCC',
// //         '-c', JSON.stringify({ function: 'DefenseTradeContract:GetOrder', Args: [orderId] })
// //     ], env)

// //     return JSON.parse(output)
// // }

// // module.exports = {
// //     deployChaincode,
// //     listWeapon,
// //     buyWeapon,
// //     approveOrder,
// //     getAllWeapons,
// //     getWeapon,
// //     getAllOrders,
// //     getOrder
// // }
// 'use strict'

// /**
//  * src/services/chaincode.service.js — PRODUCTION GRADE
//  *
//  * peer CLI async (non-blocking) + retry + timeout + structured errors
//  * Gateway SDK se better compatibility in-network ke saath
//  */

// const { spawn, spawnSync } = require('child_process')
// const path    = require('path')
// const fs      = require('fs')
// const { ROOT_DIR, CRYPTO_DIR, RGL, getBuyerConfig } = require('../config/fabric.config')

// const BIN_DIR     = path.join(ROOT_DIR, 'bin')
// const SCRIPTS_DIR = path.join(ROOT_DIR, 'network/scripts')
// const PEER_BIN    = path.join(BIN_DIR, 'peer')

// // ── Orderer config ────────────────────────────────────────────
// const ORDERER_ADDRESS  = 'orderer0.rgl-network.internal:7050'
// const ORDERER_HOSTNAME = 'orderer0.rgl-network.internal'
// const ORDERER_TLS_CERT = path.join(
//     CRYPTO_DIR,
//     'ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem'
// )

// // ── Timeouts ──────────────────────────────────────────────────
// const QUERY_TIMEOUT  = 15_000   // 15s
// const INVOKE_TIMEOUT = 60_000   // 60s
// const RETRY_ATTEMPTS = 3
// const RETRY_DELAY    = 1_000    // 1s between retries

// // ── Env builders ──────────────────────────────────────────────
// function getRGLEnv(userId = 'Admin') {
//     const domain  = 'rgl.internal'
//     const peerDir = path.join(CRYPTO_DIR, `peerOrganizations/${domain}/peers/peer0.${domain}`)
//     const userDir = path.join(CRYPTO_DIR, `peerOrganizations/${domain}/users/${userId}@${domain}/msp`)

//     if (!fs.existsSync(userDir))
//         throw new Error(`RGL user MSP not found: ${userId}@${domain} — path: ${userDir}`)

//     return {
//         ...process.env,
//         PATH                        : `${BIN_DIR}:${process.env.PATH}`,
//         FABRIC_CFG_PATH             : path.join(ROOT_DIR, 'network/config'),
//         CORE_PEER_LOCALMSPID        : 'RGLMSP',
//         CORE_PEER_ADDRESS           : RGL.peerEndpoint,
//         CORE_PEER_TLS_ENABLED       : 'true',
//         CORE_PEER_TLS_ROOTCERT_FILE : path.join(peerDir, 'tls/ca.crt'),
//         CORE_PEER_MSPCONFIGPATH     : userDir,
//     }
// }

// function getBuyerEnv(buyerId, userId = 'Admin') {
//     const cfg     = getBuyerConfig(buyerId)
//     const domain  = `${buyerId}.internal`
//     const userDir = path.join(CRYPTO_DIR, `peerOrganizations/${domain}/users/${userId}@${domain}/msp`)

//     if (!fs.existsSync(userDir))
//         throw new Error(`Buyer user MSP not found: ${userId}@${domain}\nRegister karo pehle via /api/identities`)

//     return {
//         ...process.env,
//         PATH                        : `${BIN_DIR}:${process.env.PATH}`,
//         FABRIC_CFG_PATH             : path.join(ROOT_DIR, 'network/config'),
//         CORE_PEER_LOCALMSPID        : cfg.mspId,
//         CORE_PEER_ADDRESS           : cfg.peerEndpoint,
//         CORE_PEER_TLS_ENABLED       : 'true',
//         CORE_PEER_TLS_ROOTCERT_FILE : cfg.peerTlsCert,
//         CORE_PEER_MSPCONFIGPATH     : userDir,
//     }
// }

// // ── Async peer runner ─────────────────────────────────────────
// function runPeerAsync(args, env, timeoutMs = QUERY_TIMEOUT) {
//     return new Promise((resolve, reject) => {
//         const proc   = spawn(PEER_BIN, args, { env, stdio: ['pipe', 'pipe', 'pipe'] })
//         let stdout   = ''
//         let stderr   = ''
//         let timedOut = false

//         const timer = setTimeout(() => {
//             timedOut = true
//             proc.kill('SIGTERM')
//             reject(new Error(`peer command timed out after ${timeoutMs}ms`))
//         }, timeoutMs)

//         proc.stdout.on('data', d => { stdout += d })
//         proc.stderr.on('data', d => { stderr += d })

//         proc.on('close', code => {
//             clearTimeout(timer)
//             if (timedOut) return

//             if (code !== 0) {
//                 // stderr se meaningful error nikalo
//                 const lines  = stderr.split('\n').filter(Boolean)
//                 const errMsg = lines.reverse().find(l =>
//                     /Error|error|ERRO|failed|Failed/.test(l)
//                 ) || stderr.trim() || `peer exited with code ${code}`

//                 // Clean up log noise
//                 const clean = errMsg
//                     .replace(/\d{4}-\d{2}-\d{2}.*?(ERRO|WARN|INFO)\s+\[.*?\]\s+/g, '')
//                     .trim()

//                 return reject(new Error(clean))
//             }
//             resolve(stdout.trim())
//         })

//         proc.on('error', err => {
//             clearTimeout(timer)
//             reject(new Error(`peer binary error: ${err.message} — path: ${PEER_BIN}`))
//         })
//     })
// }

// // ── Retry wrapper ─────────────────────────────────────────────
// async function withRetry(fn, attempts = RETRY_ATTEMPTS, label = '') {
//     let lastErr
//     for (let i = 1; i <= attempts; i++) {
//         try {
//             return await fn()
//         } catch (err) {
//             lastErr = err
//             // Retry nahi karna transient errors ke alawa
//             const isTransient = /timeout|timed out|connection|unavailable/i.test(err.message)
//             if (!isTransient || i === attempts) break
//             console.warn(`[CC] Retry ${i}/${attempts} for ${label}: ${err.message}`)
//             await new Promise(r => setTimeout(r, RETRY_DELAY * i))
//         }
//     }
//     throw lastErr
// }

// // ── Query helper ──────────────────────────────────────────────
// async function queryCC(channelName, fn, args, env) {
//     const output = await runPeerAsync([
//         'chaincode', 'query',
//         '-C', channelName,
//         '-n', 'DefenseTradeCC',
//         '-c', JSON.stringify({ function: fn, Args: args.map(String) }),
//     ], env, QUERY_TIMEOUT)

//     try {
//         return JSON.parse(output || 'null')
//     } catch {
//         return output
//     }
// }

// // ── Invoke helper (multi-peer endorse) ────────────────────────
// async function invokeCC(channelName, fn, args, env, extraPeerEndpoint, extraTlsCert) {
//     const rglTlsCert = path.join(
//         CRYPTO_DIR,
//         'peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt'
//     )

//     // Determine peer addresses based on env
//     const isRGLCaller = env.CORE_PEER_LOCALMSPID === 'RGLMSP'
//     const primaryEndpoint = env.CORE_PEER_ADDRESS
//     const primaryTlsCert  = env.CORE_PEER_TLS_ROOTCERT_FILE

//     const cmd = [
//         'chaincode', 'invoke',
//         '-C', channelName,
//         '-n', 'DefenseTradeCC',
//         '-c', JSON.stringify({ function: fn, Args: args.map(String) }),
//         '--peerAddresses', primaryEndpoint,
//         '--tlsRootCertFiles', primaryTlsCert,
//         '--peerAddresses', extraPeerEndpoint,
//         '--tlsRootCertFiles', extraTlsCert,
//         '-o', ORDERER_ADDRESS,
//         '--ordererTLSHostnameOverride', ORDERER_HOSTNAME,
//         '--cafile', ORDERER_TLS_CERT,
//         '--tls',
//         '--waitForEvent',
//     ]

//     return runPeerAsync(cmd, env, INVOKE_TIMEOUT)
// }

// // ══════════════════════════════════════════════════════════════
// // PUBLIC API
// // ══════════════════════════════════════════════════════════════

// // ── Deploy ────────────────────────────────────────────────────
// async function deployChaincode(channelName, buyerId,
//     ccName = 'DefenseTradeCC', ccVersion = '1.0', sequence = 1
// ) {
//     const scriptPath = path.join(SCRIPTS_DIR, 'deploy-chaincode.sh')
//     if (!fs.existsSync(scriptPath))
//         throw new Error(`deploy-chaincode.sh not found: ${scriptPath}`)

//     const result = spawnSync('bash', [
//         scriptPath,
//         '--channel',    channelName,
//         '--buyer-id',   buyerId,
//         '--cc-name',    ccName,
//         '--cc-version', ccVersion,
//         '--sequence',   String(sequence),
//     ], {
//         encoding : 'utf8',
//         stdio    : ['pipe', 'pipe', 'pipe'],
//         env      : {
//             ...process.env,
//             PATH            : `${BIN_DIR}:${process.env.PATH}`,
//             FABRIC_CFG_PATH : path.join(ROOT_DIR, 'network/config'),
//         }
//     })

//     const stdout = result.stdout?.trim() || ''
//     const stderr = result.stderr?.trim() || ''
//     if (result.status !== 0) {
//         const lines  = (stderr || stdout).split('\n').filter(Boolean)
//         const errMsg = lines.reverse().find(l => /\[ERROR\]|Error|error/.test(l))
//         throw new Error(errMsg || stderr || stdout || 'Deploy failed')
//     }
//     return { success: true, output: stdout }
// }

// // ── ListWeapon ────────────────────────────────────────────────
// async function listWeapon(channelName, buyerId, weaponData, callerUserId = 'Admin') {
//     const cfg = getBuyerConfig(buyerId)
//     const env = getRGLEnv(callerUserId)
//     const { id, name, description = '', price, quantity } = weaponData

//     await withRetry(() =>
//         invokeCC(
//             channelName,
//             'DefenseTradeContract:ListWeapon',
//             [id, name, description, String(price), String(quantity)],
//             env,
//             cfg.peerEndpoint,
//             cfg.peerTlsCert
//         ), RETRY_ATTEMPTS, 'ListWeapon'
//     )

//     return { success: true, message: `Weapon ${id} listed on ${channelName}` }
// }

// // ── BuyWeapon ─────────────────────────────────────────────────
// async function buyWeapon(channelName, buyerId, orderData, callerUserId) {
//     if (!callerUserId) throw new Error('callerUserId required — buyer user jo sign karega')

//     const cfg = getBuyerConfig(buyerId)
//     const env = getBuyerEnv(buyerId, callerUserId)
//     const { orderId, weaponId, quantity } = orderData

//     const rglTlsCert = path.join(
//         CRYPTO_DIR,
//         'peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt'
//     )

//     await withRetry(() =>
//         invokeCC(
//             channelName,
//             'DefenseTradeContract:BuyWeapon',
//             [orderId, weaponId, String(quantity)],
//             env,
//             RGL.peerEndpoint,
//             rglTlsCert
//         ), RETRY_ATTEMPTS, 'BuyWeapon'
//     )

//     return { success: true, message: `Order ${orderId} placed by ${callerUserId}@${buyerId}` }
// }

// // ── ApproveOrder ──────────────────────────────────────────────
// async function approveOrder(channelName, buyerId, orderId, callerUserId = 'Admin') {
//     const cfg = getBuyerConfig(buyerId)
//     const env = getRGLEnv(callerUserId)

//     await withRetry(() =>
//         invokeCC(
//             channelName,
//             'DefenseTradeContract:ApproveOrder',
//             [orderId],
//             env,
//             cfg.peerEndpoint,
//             cfg.peerTlsCert
//         ), RETRY_ATTEMPTS, 'ApproveOrder'
//     )

//     return { success: true, message: `Order ${orderId} approved` }
// }

// // ── GetAllWeapons ─────────────────────────────────────────────
// async function getAllWeapons(channelName, buyerId, callerUserId = 'Admin') {
//     const env    = getRGLEnv()
//     const result = await withRetry(() =>
//         queryCC(channelName, 'DefenseTradeContract:GetAllWeapons', [], env),
//         RETRY_ATTEMPTS, 'GetAllWeapons'
//     )
//     return Array.isArray(result) ? result : []
// }

// // ── GetWeapon ─────────────────────────────────────────────────
// async function getWeapon(channelName, weaponId, buyerId, callerUserId = 'Admin') {
//     const env = getRGLEnv()
//     return withRetry(() =>
//         queryCC(channelName, 'DefenseTradeContract:GetWeapon', [weaponId], env),
//         RETRY_ATTEMPTS, 'GetWeapon'
//     )
// }

// // ── GetAllOrders ──────────────────────────────────────────────
// async function getAllOrders(channelName, buyerId, callerUserId) {
//     if (!callerUserId) throw new Error('callerUserId required')
//     const env    = getBuyerEnv(buyerId, callerUserId)
//     const result = await withRetry(() =>
//         queryCC(channelName, 'DefenseTradeContract:GetAllOrders', [], env),
//         RETRY_ATTEMPTS, 'GetAllOrders'
//     )
//     return Array.isArray(result) ? result : []
// }

// // ── GetOrder ──────────────────────────────────────────────────
// async function getOrder(channelName, buyerId, orderId, callerUserId) {
//     if (!callerUserId) throw new Error('callerUserId required')
//     const env = getBuyerEnv(buyerId, callerUserId)
//     return withRetry(() =>
//         queryCC(channelName, 'DefenseTradeContract:GetOrder', [orderId], env),
//         RETRY_ATTEMPTS, 'GetOrder'
//     )
// }

// module.exports = {
//     deployChaincode,
//     listWeapon,
//     buyWeapon,
//     approveOrder,
//     getAllWeapons,
//     getWeapon,
//     getAllOrders,
//     getOrder,
// }


'use strict'

/**
 * src/services/chaincode.service.js — PRODUCTION GRADE
 *
 * peer CLI async (non-blocking) + retry + timeout + structured errors
 * Gateway SDK se better compatibility in-network ke saath
 */

const { spawn, spawnSync } = require('child_process')
const path    = require('path')
const fs      = require('fs')
const { ROOT_DIR, CRYPTO_DIR, RGL, getBuyerConfig } = require('../config/fabric.config')
const { getGateway,getBuyerGatewayConfig,getRGLGatewayConfig } = require('../fabric/gateway.js')

const BIN_DIR     = path.join(ROOT_DIR, 'bin')
const SCRIPTS_DIR = path.join(ROOT_DIR, 'network/scripts')
const PEER_BIN    = path.join(BIN_DIR, 'peer')

// ── Orderer config ────────────────────────────────────────────
const ORDERER_ADDRESS  = 'orderer0.rgl-network.internal:7050'
const ORDERER_HOSTNAME = 'orderer0.rgl-network.internal'
const ORDERER_TLS_CERT = path.join(
    CRYPTO_DIR,
    'ordererOrganizations/rgl-network.internal/orderers/orderer0.rgl-network.internal/msp/tlscacerts/tlsca.rgl-network.internal-cert.pem'
)

// ── Timeouts ──────────────────────────────────────────────────
const QUERY_TIMEOUT  = 15_000   // 15s
const INVOKE_TIMEOUT = 60_000   // 60s
const RETRY_ATTEMPTS = 3
const RETRY_DELAY    = 1_000    // 1s between retries

// ── Env builders ──────────────────────────────────────────────
function getRGLEnv(userId = 'Admin') {
    const domain  = 'rgl.internal'
    const peerDir = path.join(CRYPTO_DIR, `peerOrganizations/${domain}/peers/peer0.${domain}`)
    const userDir = path.join(CRYPTO_DIR, `peerOrganizations/${domain}/users/${userId}@${domain}/msp`)

    if (!fs.existsSync(userDir))
        throw new Error(`RGL user MSP not found: ${userId}@${domain} — path: ${userDir}`)

    return {
        ...process.env,
        PATH                        : `${BIN_DIR}:${process.env.PATH}`,
        FABRIC_CFG_PATH             : path.join(ROOT_DIR, 'network/config'),
        CORE_PEER_LOCALMSPID        : 'RGLMSP',
        CORE_PEER_ADDRESS           : RGL.peerEndpoint,
        CORE_PEER_TLS_ENABLED       : 'true',
        CORE_PEER_TLS_ROOTCERT_FILE : path.join(peerDir, 'tls/ca.crt'),
        CORE_PEER_TLS_CLIENTAUTHREQUIRED : 'false',
        CORE_PEER_MSPCONFIGPATH     : userDir,
    }
}

function getBuyerEnv(buyerId, userId = 'Admin') {
    const cfg     = getBuyerConfig(buyerId)
    const domain  = `${buyerId}.internal`
    const userDir = path.join(CRYPTO_DIR, `peerOrganizations/${domain}/users/${userId}@${domain}/msp`)

    if (!fs.existsSync(userDir))
        throw new Error(`Buyer user MSP not found: ${userId}@${domain}\nRegister karo pehle via /api/identities`)

    return {
        ...process.env,
        PATH                        : `${BIN_DIR}:${process.env.PATH}`,
        FABRIC_CFG_PATH             : path.join(ROOT_DIR, 'network/config'),
        CORE_PEER_LOCALMSPID        : cfg.mspId,
        CORE_PEER_ADDRESS           : `peer0.${domain}:7051`,
        CORE_PEER_TLS_ENABLED       : 'true',
        CORE_PEER_TLS_ROOTCERT_FILE : cfg.peerTlsCert,
        CORE_PEER_TLS_CLIENTAUTHREQUIRED : 'false',
        CORE_PEER_MSPCONFIGPATH     : userDir,
    }
}

// ── Async peer runner ─────────────────────────────────────────
function runPeerAsync(args, env, timeoutMs = QUERY_TIMEOUT) {
    return new Promise((resolve, reject) => {
        const proc   = spawn(PEER_BIN, args, { env, stdio: ['pipe', 'pipe', 'pipe'] })
        let stdout   = ''
        let stderr   = ''
        let timedOut = false

        const timer = setTimeout(() => {
            timedOut = true
            proc.kill('SIGTERM')
            reject(new Error(`peer command timed out after ${timeoutMs}ms`))
        }, timeoutMs)

        proc.stdout.on('data', d => { stdout += d })
        proc.stderr.on('data', d => { stderr += d })

        proc.on('close', code => {
            clearTimeout(timer)
            if (timedOut) return

            if (code !== 0) {
                // stderr se meaningful error nikalo
                const lines  = stderr.split('\n').filter(Boolean)
                const errMsg = lines.reverse().find(l =>
                    /Error|error|ERRO|failed|Failed/.test(l)
                ) || stderr.trim() || `peer exited with code ${code}`

                // Clean up log noise
                const clean = errMsg
                    .replace(/\d{4}-\d{2}-\d{2}.*?(ERRO|WARN|INFO)\s+\[.*?\]\s+/g, '')
                    .trim()

                return reject(new Error(clean))
            }
            resolve(stdout.trim())
        })

        proc.on('error', err => {
            clearTimeout(timer)
            reject(new Error(`peer binary error: ${err.message} — path: ${PEER_BIN}`))
        })
    })
}

// ── Retry wrapper ─────────────────────────────────────────────
async function withRetry(fn, attempts = RETRY_ATTEMPTS, label = '') {
    let lastErr
    for (let i = 1; i <= attempts; i++) {
        try {
            return await fn()
        } catch (err) {
            lastErr = err
            // Retry nahi karna transient errors ke alawa
            const isTransient = /timeout|timed out|connection|unavailable/i.test(err.message)
            if (!isTransient || i === attempts) break
            console.warn(`[CC] Retry ${i}/${attempts} for ${label}: ${err.message}`)
            await new Promise(r => setTimeout(r, RETRY_DELAY * i))
        }
    }
    throw lastErr
}

// ── Query helper ──────────────────────────────────────────────
async function queryCC(channelName, fn, args, env) {
    const output = await runPeerAsync([
        'chaincode', 'query',
        '-C', channelName,
        '-n', 'DefenseTradeCC',
        '-c', JSON.stringify({ function: fn, Args: args.map(String) }),
    ], env, QUERY_TIMEOUT)

    try {
        return JSON.parse(output || 'null')
    } catch {
        return output
    }
}

// ── Invoke helper (multi-peer endorse) ────────────────────────
async function invokeCC(channelName, fn, args, env, extraPeerEndpoint, extraTlsCert) {
    const rglTlsCert = path.join(
        CRYPTO_DIR,
        'peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt'
    )

    // Determine peer addresses based on env
    const isRGLCaller = env.CORE_PEER_LOCALMSPID === 'RGLMSP'
    const primaryEndpoint = env.CORE_PEER_ADDRESS
    const primaryTlsCert  = env.CORE_PEER_TLS_ROOTCERT_FILE

    const cmd = [
        'chaincode', 'invoke',
        '-C', channelName,
        '-n', 'DefenseTradeCC',
        '-c', JSON.stringify({ function: fn, Args: args.map(String) }),
        '--peerAddresses', primaryEndpoint,
        '--tlsRootCertFiles', primaryTlsCert,
        '--peerAddresses', extraPeerEndpoint,
        '--tlsRootCertFiles', extraTlsCert,
        '-o', ORDERER_ADDRESS,
        '--ordererTLSHostnameOverride', ORDERER_HOSTNAME,
        '--cafile', ORDERER_TLS_CERT,
        '--tls',
        '--waitForEvent',
    ]

    return runPeerAsync(cmd, env, INVOKE_TIMEOUT)
}

// ══════════════════════════════════════════════════════════════
// PUBLIC API
// ══════════════════════════════════════════════════════════════

// ── Deploy ────────────────────────────────────────────────────
async function deployChaincode(channelName, buyerId,
    ccName = 'DefenseTradeCC', ccVersion = '1.0', sequence = 1
) {
    const scriptPath = path.join(SCRIPTS_DIR, 'deploy-chaincode.sh')
    if (!fs.existsSync(scriptPath))
        throw new Error(`deploy-chaincode.sh not found: ${scriptPath}`)

    const result = spawnSync('bash', [
        scriptPath,
        '--channel',    channelName,
        '--buyer-id',   buyerId,
        '--cc-name',    ccName,
        '--cc-version', ccVersion,
        '--sequence',   String(sequence),
    ], {
        encoding : 'utf8',
        stdio    : ['pipe', 'pipe', 'pipe'],
        env      : {
            ...process.env,
            PATH            : `${BIN_DIR}:${process.env.PATH}`,
            FABRIC_CFG_PATH : path.join(ROOT_DIR, 'network/config'),
        }
    })

    const stdout = result.stdout?.trim() || ''
    const stderr = result.stderr?.trim() || ''
    if (result.status !== 0) {
        const lines  = (stderr || stdout).split('\n').filter(Boolean)
        const errMsg = lines.reverse().find(l => /\[ERROR\]|Error|error/.test(l))
        throw new Error(errMsg || stderr || stdout || 'Deploy failed')
    }
    return { success: true, output: stdout }
}

// ── ListWeapon ────────────────────────────────────────────────
async function listWeapon(channelName, buyerId, weaponData, callerUserId = 'Admin') {
    const cfg = getBuyerConfig(buyerId)
    const env = getRGLEnv(callerUserId)
    const { id, name, description = '', price, quantity } = weaponData

    await withRetry(() =>
        invokeCC(
            channelName,
            'DefenseTradeContract:ListWeapon',
            [id, name, description, String(price), String(quantity)],
            env,
            cfg.peerEndpoint,
            cfg.peerTlsCert
        ), RETRY_ATTEMPTS, 'ListWeapon'
    )

    return { success: true, message: `Weapon ${id} listed on ${channelName}` }
}

// ── BuyWeapon ─────────────────────────────────────────────────
// async function buyWeapon(channelName, buyerId, orderData, callerUserId) {
//     console.log("-----------",channelName,buyerId,callerUserId);
//     if (!callerUserId) throw new Error('callerUserId required — buyer user jo sign karega')

//     const cfg = getBuyerConfig(buyerId)
//     const env = getBuyerEnv(buyerId, callerUserId)
//     const { orderId, weaponId, quantity } = orderData

//     const rglTlsCert = path.join(
//         CRYPTO_DIR,
//         'peerOrganizations/rgl.internal/peers/peer0.rgl.internal/tls/ca.crt'
//     )

//     await withRetry(() =>
//         invokeCC(
//             channelName,
//             'DefenseTradeContract:BuyWeapon',
//             [orderId, weaponId, String(quantity)],
//             env,
//             RGL.peerEndpoint,
//             rglTlsCert
//         ), RETRY_ATTEMPTS, 'BuyWeapon'
//     )

//     return { success: true, message: `Order ${orderId} placed by ${callerUserId}@${buyerId}` }
// }



async function buyWeapon(channelName, buyerId, orderData, callerUserId) {
    console.log("-----------", channelName, buyerId, callerUserId);

    if (!channelName) throw new Error('channelName required')
    if (!buyerId) throw new Error('buyerId required')
    if (!callerUserId) throw new Error('callerUserId required')

    const gateway = await getGateway(
        getBuyerGatewayConfig(buyerId, callerUserId)
    )

    try {
        const network  = gateway.getNetwork(channelName)
        const contract = network.getContract('DefenseTradeCC')

        const { orderId, weaponId, quantity } = orderData

        // 🔥 STEP 1: proposal
       const proposal = contract.newProposal('DefenseTradeContract:BuyWeapon', {
            arguments: [orderId, weaponId, String(quantity)]
        })

        // 🔥 STEP 2: endorse
        const endorsed = await proposal.endorse()
        console.log("✅ ENDORSED")

        // 🔥 STEP 3: submit (NO WAIT)
        const submitted = await endorsed.submit()
        console.log("✅ SUBMITTED")

        // ❌ NO commit wait (yehi hang kar raha tha)
        // await submitted.getStatus()

        return {
            success: true,
            message: `Order ${orderId} submitted (not waiting for commit)`
        }

    } 
   catch (err) {
    console.error("FULL ERROR:", err)
    console.error("DETAILS:", err.details)
    throw new Error(`BuyWeapon failed: ${err.message}`)
} finally {
    gateway.close()
}
}

// // ── ApproveOrder ──────────────────────────────────────────────
// async function approveOrder(channelName, buyerId, orderId, callerUserId = 'Admin') {
//     const cfg = getBuyerConfig(buyerId)
//     const env = getRGLEnv(callerUserId)

//     await withRetry(() =>
//         invokeCC(
//             channelName,
//             'DefenseTradeContract:ApproveOrder',
//             [orderId],
//             env,
//             cfg.peerEndpoint,
//             cfg.peerTlsCert
//         ), RETRY_ATTEMPTS, 'ApproveOrder'
//     )

//     return { success: true, message: `Order ${orderId} approved` }
// }

async function approveOrder(channelName, buyerId, orderId, callerUserId = 'Admin') {
    console.log("----------- APPROVE", channelName, buyerId, callerUserId);

    if (!channelName) throw new Error('channelName required')
    if (!buyerId) throw new Error('buyerId required')

    const gateway = await getGateway(
        getRGLGatewayConfig(callerUserId)
    )

    try {
        const network  = gateway.getNetwork(channelName)
        const contract = network.getContract('DefenseTradeCC')

        // 🔥 FIXED FLOW
        const proposal = contract.newProposal('DefenseTradeContract:ApproveOrder', {
            arguments: [orderId], // ✅ correct
            // endorsingOrganizations: ['RGLMSP', 'VisheshgunsellerMSP'] // ✅ correct key
        })

        const endorsed = await proposal.endorse()
        await endorsed.submit()

        console.log("✅ APPROVE SUBMITTED")

        return {
            success: true,
            message: `Order ${orderId} approved`
        }

    } catch (err) {
        console.error("FULL ERROR:", err)
        console.error("DETAILS:", err.details)

        throw new Error(`ApproveOrder failed: ${err.message}`)
    } finally {
        gateway.close()
    }
}
// ── GetAllWeapons ─────────────────────────────────────────────
async function getAllWeapons(channelName, buyerId, callerUserId = 'Admin') {
    const env    = getRGLEnv()
    const result = await withRetry(() =>
        queryCC(channelName, 'DefenseTradeContract:GetAllWeapons', [], env),
        RETRY_ATTEMPTS, 'GetAllWeapons'
    )
    return Array.isArray(result) ? result : []
}


async function getAllWeapons(channelName, buyerId, callerUserId = 'Admin') {
    console.log("Hello World");
    if (!channelName) throw new Error('channelName required')

    const gateway = await getGateway(
        getRGLGatewayConfig(callerUserId)
    )

    console.log("----Gateway",gateway);

    try {
        const network  = gateway.getNetwork(channelName)
        const contract = network.getContract('DefenseTradeCC')

        const resultBytes = await contract.evaluateTransaction(
            'GetAllWeapons'
        )
const raw = Buffer.from(resultBytes).toString('utf8').trim()

console.log("RAW:", raw)

const result = JSON.parse(raw)

return result
    } catch (err) {
        throw new Error(`GetAllWeapons failed: ${err.message}`)
    } finally {
        gateway.close()
    }
}
// ── GetWeapon ─────────────────────────────────────────────────
async function getWeapon(channelName, weaponId, buyerId, callerUserId = 'Admin') {
    const env = getRGLEnv()
    return withRetry(() =>
        queryCC(channelName, 'DefenseTradeContract:GetWeapon', [weaponId], env),
        RETRY_ATTEMPTS, 'GetWeapon'
    )
}

// ── GetAllOrders ──────────────────────────────────────────────
// async function getAllOrders(channelName, buyerId, callerUserId) {
//     if (!callerUserId) throw new Error('callerUserId required')
//     const env    = getBuyerEnv(buyerId, callerUserId)
//     const result = await withRetry(() =>
//         queryCC(channelName, 'DefenseTradeContract:GetAllOrders', [], env),
//         RETRY_ATTEMPTS, 'GetAllOrders'
//     )
//     return Array.isArray(result) ? result : []
// }

async function getAllOrders(channelName,buyerId,callerUserId){
    if(!channelName) throw new Error('channelName required')
        const gateway = await getGateway(
            getBuyerGatewayConfig(buyerId,callerUserId)
        )

        try {
            const network  = gateway.getNetwork(channelName)
            const contract = network.getContract('DefenseTradeCC')

            const resultBytes = await contract.evaluateTransaction(
                'GetAllOrders'
            )
            const raw = Buffer.from(resultBytes).toString('utf8').trim()

            console.log("RAW:", raw)

            const result = JSON.parse(raw)

            return result
        } catch (err) {
            throw new Error(`GetAllOrders failed: ${err.message}`)
        } finally {
            gateway.close()
        }
}

// ── GetOrder ──────────────────────────────────────────────────
async function getOrder(channelName, buyerId, orderId, callerUserId) {
    if (!callerUserId) throw new Error('callerUserId required')
    const env = getBuyerEnv(buyerId, callerUserId)
    return withRetry(() =>
        queryCC(channelName, 'DefenseTradeContract:GetOrder', [orderId], env),
        RETRY_ATTEMPTS, 'GetOrder'
    )
}

module.exports = {
    deployChaincode,
    listWeapon,
    buyWeapon,
    approveOrder,
    getAllWeapons,
    getWeapon,
    getAllOrders,
    getOrder,
}
