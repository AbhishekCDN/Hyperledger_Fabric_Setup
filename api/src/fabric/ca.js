'use strict'

const FabricCAServices = require('fabric-ca-client')
const { User }         = require('fabric-common')
const { RGL }          = require('../config/fabric.config')
const fs               = require('fs')
const path             = require('path')

let caClient = null

function getCAClient() {
  if (!caClient) {
    caClient = new FabricCAServices(
      RGL.caUrl,
      { trustedRoots: [], verify: false },
      'ca-rgl'
    )
    console.log('CA Client created:', RGL.caUrl)
  }
  return caClient
}


async function getAdminUser() {
  const ca = getCAClient()
  const enrollment = await ca.enroll({
    enrollmentID     : RGL.caAdmin,
    enrollmentSecret : RGL.caSecret,
  })
  const adminUser = new User(RGL.caAdmin)
  await adminUser.setEnrollment(
    enrollment.key,
    enrollment.certificate,
    RGL.mspId
  )
  console.log('Admin enrolled OK')
  return adminUser
}

async function registerAndEnrollUser(userId, mspId) {
  const ca        = getCAClient()
  const adminUser = await getAdminUser()

  // Register
  const secret = await ca.register({
    enrollmentID   : userId,
    role           : 'client',
    affiliation    : '',
    maxEnrollments : -1,
    attrs          : [],
  }, adminUser)
  console.log('User registered OK:', userId)

  // Enroll
  const enrollment = await ca.enroll({
    enrollmentID     : userId,
    enrollmentSecret : secret,
  })
  console.log('User enrolled OK:', userId)

  return {
    certificate : enrollment.certificate,
    privateKey  : enrollment.key.toBytes(),
    mspId       : mspId || RGL.mspId,
  }
}

async function getAdminIdentity() {
  const ca = getCAClient()
  const enrollment = await ca.enroll({
    enrollmentID     : RGL.caAdmin,
    enrollmentSecret : RGL.caSecret,
  })
  return {
    certificate : enrollment.certificate,
    privateKey  : enrollment.key.toBytes(),
    mspId       : RGL.mspId,
  }
}

module.exports = {
  getCAClient,
  getAdminUser,
  registerAndEnrollUser,
  getAdminIdentity,
}
