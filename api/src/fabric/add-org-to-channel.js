'use strict'

const { spawnSync } = require('child_process')
const path          = require('path')
const { ROOT_DIR, CRYPTO_DIR } = require('../config/fabric.config')

const SCRIPTS_DIR = path.join(ROOT_DIR, 'network/scripts')

// ── Helper: bash script run karo ──────────────────────────────
function runScript(args, opts = {}) {
    const result = spawnSync('bash', args, {
        encoding : 'utf8',
        stdio    : ['pipe', 'pipe', 'pipe'],
        env      : {
            ...process.env,
            PATH                  : `${path.join(ROOT_DIR, 'bin')}:${process.env.PATH}`,
            FABRIC_PROJECT_ROOT   : ROOT_DIR,
            FABRIC_CFG_PATH       : path.join(ROOT_DIR, 'network/config'),
            FABRIC_CA_CLIENT_HOME : CRYPTO_DIR,
        },
        ...opts
    })
    return {
        ok  : result.status === 0,
        out : result.stdout?.trim() || '',
        err : result.stderr?.trim() || ''
    }
}

// ── Validation ────────────────────────────────────────────────
function validateInput(channelName, newOrgId) {
    if (!channelName) throw new Error('channelName is required')
    if (!newOrgId)    throw new Error('newOrgId is required')

    if (!/^[a-z0-9-]+$/.test(channelName))
        throw new Error('channelName must be lowercase alphanumeric with hyphens')

    if (!/^[a-z0-9]+$/.test(newOrgId))
        throw new Error('newOrgId must be lowercase alphanumeric (e.g. buyer2)')

    if (['rgl', 'orderer'].includes(newOrgId))
        throw new Error(`newOrgId '${newOrgId}' is reserved`)
}

// ── Main: org ko existing channel mein add karo ───────────────
async function addOrgToChannel(channelName, newOrgId) {
    validateInput(channelName, newOrgId)

    console.log(`[INFO] Adding ${newOrgId} to channel ${channelName}...`)

    const result = runScript([
        path.join(SCRIPTS_DIR, 'add-org-to-channel.sh'),
        '--channel', channelName,
        '--new-org', newOrgId
    ])

    // Script output stream karo
    if (result.out) console.log('[SCRIPT]', result.out)
    if (result.err) console.log('[SCRIPT-ERR]', result.err)

    if (!result.ok) {
        throw new Error(
            `Failed to add ${newOrgId} to ${channelName}:\n${result.err || result.out}`
        )
    }

    const newOrgMsp = newOrgId.charAt(0).toUpperCase() + newOrgId.slice(1) + 'MSP'

    return {
        success     : true,
        channelName,
        newOrgId,
        newOrgMsp,
        message     : `${newOrgMsp} successfully added to ${channelName}`,
        steps: {
            channelConfig : 'updated',
            tlsCerts      : 'fixed',
            peerJoined    : 'yes',
            anchorPeer    : 'set',
            pdcCollections: 'updated',
            chaincode     : 'upgraded'
        }
    }
}


module.exports = { addOrgToChannel }



