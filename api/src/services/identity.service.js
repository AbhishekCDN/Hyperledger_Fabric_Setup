// 'use strict'

// const path = require('path')
// const fs   = require('fs')
// const { registerAndEnrollUser }                    = require('../fabric/ca')
// const { putIdentity, getIdentity, identityExists } = require('../fabric/wallet')
// const { CRYPTO_DIR }                               = require('../config/fabric.config')

// // MSP folder structure banana — exactly jaisa cryptogen/fabric-ca banata hai
// function createUserMSPFolder(domain, username, certificate, privateKey) {
//   const userDir = path.join(CRYPTO_DIR, 'peerOrganizations', domain, 'users', username + '@' + domain)
//   const mspDir  = path.join(userDir, 'msp')

//   // Sab folders banao
//   const dirs = [
//     path.join(mspDir, 'cacerts'),
//     path.join(mspDir, 'signcerts'),
//     path.join(mspDir, 'keystore'),
//     path.join(mspDir, 'user'),
//   ]
//   dirs.forEach(d => fs.mkdirSync(d, { recursive: true }))

//   // 1. signcerts/cert.pem — user ka certificate
//   fs.writeFileSync(path.join(mspDir, 'signcerts', 'cert.pem'), certificate)
//   console.log('  signcerts/cert.pem written')

//   // 2. keystore/*_sk — private key
//   const keyName = require('crypto').randomBytes(32).toString('hex') + '_sk'
//   fs.writeFileSync(path.join(mspDir, 'keystore', keyName), privateKey)
//   console.log('  keystore/' + keyName + ' written')

//   // 3. cacerts — CA certificate copy karo
//   const caCertSrc = path.join(CRYPTO_DIR, 'fabric-ca', 'rgl', 'tls-cert.pem')
//   const caCertDst = path.join(mspDir, 'cacerts', 'ca-rgl-internal-7054.pem')
//   if (fs.existsSync(caCertSrc)) {
//     fs.copyFileSync(caCertSrc, caCertDst)
//     console.log('  cacerts/ca-rgl-internal-7054.pem copied')
//   }

//   // 4. IssuerPublicKey — CA folder se copy karo
//   const issuerPubSrc = path.join(CRYPTO_DIR, 'fabric-ca', 'rgl', 'IssuerPublicKey')
//   const issuerPubDst = path.join(mspDir, 'IssuerPublicKey')
//   if (fs.existsSync(issuerPubSrc)) {
//     fs.copyFileSync(issuerPubSrc, issuerPubDst)
//     console.log('  IssuerPublicKey copied')
//   }

//   // 5. IssuerRevocationPublicKey — CA folder se copy karo
//   const issuerRevSrc = path.join(CRYPTO_DIR, 'fabric-ca', 'rgl', 'IssuerRevocationPublicKey')
//   const issuerRevDst = path.join(mspDir, 'IssuerRevocationPublicKey')
//   if (fs.existsSync(issuerRevSrc)) {
//     fs.copyFileSync(issuerRevSrc, issuerRevDst)
//     console.log('  IssuerRevocationPublicKey copied')
//   }

//   // 6. config.yaml — existing user se copy karo
//   const configSrc = path.join(CRYPTO_DIR, 'peerOrganizations', domain, 'users', 'User1@' + domain, 'msp', 'config.yaml')
//   const configDst = path.join(mspDir, 'config.yaml')
//   if (fs.existsSync(configSrc)) {
//     fs.copyFileSync(configSrc, configDst)
//     console.log('  config.yaml copied')
//   }

//   console.log('MSP folder created:', userDir)
//   return userDir
// }

// // Naya user banao
// async function createIdentity(userId, mspId) {
//   // Wallet check — already exist karta hai?
//   if (identityExists(userId)) {
//     console.log('Identity already exists in wallet:', userId)
//     return getIdentity(userId)
//   }

//   // CA se register + enroll
//   const { certificate, privateKey, mspId: resolvedMsp } =
//     await registerAndEnrollUser(userId, mspId)

//   // Wallet mein save karo (file based)
//   const identity = putIdentity(userId, certificate, privateKey, resolvedMsp)

//   // Crypto folder mein MSP structure banao
//   // userId format: username@domain  jaise produser1@buyer1.internal
//   const atIndex  = userId.indexOf('@')
//   if (atIndex !== -1) {
//     const username = userId.substring(0, atIndex)
//     const domain   = userId.substring(atIndex + 1)
//     const orgPath  = path.join(CRYPTO_DIR, 'peerOrganizations', domain)

//     if (fs.existsSync(orgPath)) {
//       createUserMSPFolder(domain, username, certificate, privateKey)
//     } else {
//       console.warn('Org path not found, skipping MSP folder creation:', orgPath)
//     }
//   }

//   return identity
// }

// async function getIdentityByLabel(label) {
//   const identity = getIdentity(label)
//   return identity
// }

// module.exports = { createIdentity, getIdentityByLabel }


'use strict'

const { spawnSync } = require('child_process')
const path          = require('path')
const fs            = require('fs')
const { ROOT_DIR, CRYPTO_DIR, BUYERS_JSON } = require('../config/fabric.config')
const { putIdentity, getIdentity, identityExists } = require('../fabric/wallet')

const SCRIPTS_DIR = path.join(ROOT_DIR, 'network/scripts')

// ── Helper: bash script run karo — exactly jaisa buyer.service mein ─
function runScript(scriptArgs) {
  const result = spawnSync('bash', scriptArgs, {
    encoding : 'utf8',
    stdio    : ['pipe', 'pipe', 'pipe'],
    env      : {
      ...process.env,
      PATH                : `${path.join(ROOT_DIR, 'bin')}:${process.env.PATH}`,
      FABRIC_PROJECT_ROOT : ROOT_DIR,
      FABRIC_CFG_PATH     : path.join(ROOT_DIR, 'network/config'),
      FABRIC_CA_CLIENT_HOME : CRYPTO_DIR,
    }
  })
  return {
    ok  : result.status === 0,
    out : result.stdout?.trim() || '',
    err : result.stderr?.trim() || ''
  }
}

// ── Register user via bash script (add-identity.sh add-user) ─
async function createIdentity(userId, mspId, buyerId) {
  if (!buyerId) throw new Error('buyerId required')
  if (!userId)  throw new Error('userId required')

  const domain      = `${buyerId}.internal`
  const username    = userId.includes('@') ? userId.split('@')[0] : userId
  const identity    = `${username}@${domain}`
  const walletLabel = identity

  // Wallet mein already hai?
  if (identityExists(walletLabel)) {
    console.log('Identity already in wallet:', walletLabel)
    return { identity: walletLabel, alreadyExists: true, ...getIdentity(walletLabel) }
  }

  // Bash script se user register + enroll karo
  // ./network/scripts/add-identity.sh add-user <ORG_ID> <USERNAME>
  console.log(`[SCRIPT] Running add-identity.sh add-user ${buyerId} ${username}`)

  const result = runScript([
    '-c',
    `
      source "${SCRIPTS_DIR}/lib/utils.sh"
      source "${SCRIPTS_DIR}/lib/crypto.sh"
      add_org_user "${ROOT_DIR}" "${buyerId}" "${username}"
    `
  ])

  console.log('[SCRIPT] stdout:', result.out)
  if (result.err) console.log('[SCRIPT] stderr:', result.err)

  if (!result.ok) {
    throw new Error(`User registration failed:\n${result.err || result.out}`)
  }

  // Cert file path — bash script ne yahan banaya
  const certFile = path.join(
    CRYPTO_DIR, 'peerOrganizations', domain,
    'users', identity, 'msp', 'signcerts', 'cert.pem'
  )
  const keyDir = path.join(
    CRYPTO_DIR, 'peerOrganizations', domain,
    'users', identity, 'msp', 'keystore'
  )

  if (!fs.existsSync(certFile)) {
    throw new Error(`Cert not found after script ran: ${certFile}`)
  }

  // Cert + key padhke wallet mein save karo
  const certificate = fs.readFileSync(certFile, 'utf8')
  const keyFiles    = fs.readdirSync(keyDir)
  const keyFile     = keyFiles.find(f => f.endsWith('_sk') || f.endsWith('.pem'))
  if (!keyFile) throw new Error(`Private key not found in: ${keyDir}`)
  const privateKey  = fs.readFileSync(path.join(keyDir, keyFile), 'utf8')

  const resolvedMsp = mspId ||
    `${buyerId.charAt(0).toUpperCase() + buyerId.slice(1)}MSP`

  // Wallet mein save karo
  putIdentity(walletLabel, certificate, privateKey, resolvedMsp)

  // Secret — bash script same pattern use karta hai
  const secret = `${username}-${buyerId}-secret`

  return {
    identity,
    username,
    domain,
    mspId   : resolvedMsp,
    secret,
    certFile,
  }
}

async function getIdentityByLabel(label) {
  return getIdentity(label)
}

module.exports = { createIdentity, getIdentityByLabel }