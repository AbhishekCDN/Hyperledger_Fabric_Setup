// api folder se run karo
process.chdir('/home/abhishekkothiya/Desktop/html/Learning/TLG_Fabric/rgl-fabric-network/api')

const ca = require('../fabric/ca')

async function main() {
  console.log('\n=== TEST 1: Admin Enroll ===')
  const adminUser = await ca.getAdminUser()
  console.log('Admin Name:', adminUser.getName())
  console.log('Admin MSP :', adminUser.getMspid())

  console.log('\n=== TEST 2: Register + Enroll New User ===')
  const identity = await ca.registerAndEnrollUser(
    'buyer1-user1@buyer1.internal',
    'Buyer1MSP'
  )
  console.log('Certificate (first 60):', identity.certificate.slice(0, 60))
  console.log('PrivateKey  (first 60):', identity.privateKey.slice(0, 60))
  console.log('MspId:', identity.mspId)

  console.log('\n✅ ALL TESTS PASSED!')
}

main().catch(e => console.error('❌ ERROR:', e.message))
