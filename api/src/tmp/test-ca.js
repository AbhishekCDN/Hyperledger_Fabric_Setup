const FabricCAServices = require('fabric-ca-client');
const { User } = require('fabric-common');

async function main() {
  // Step 1: CA client banao
  const caClient = new FabricCAServices(
    'https://localhost:7054',
    { trustedRoots: [], verify: false },
    'ca-rgl'
  );
  console.log('CA Client created OK');

  // Step 2: Admin enroll
  const enrollment = await caClient.enroll({
    enrollmentID: 'rgl-admin',
    enrollmentSecret: 'rgl-admin-secret',
  });
  console.log('Admin enrolled OK');
  console.log('Cert:', enrollment.certificate.slice(0, 60));

  // Step 3: Admin User banao
  const adminUser = new User('rgl-admin');
  await adminUser.setEnrollment(
    enrollment.key,
    enrollment.certificate,
    'RglMSP'
  );
  console.log('Admin user set OK');

  // Step 4: Register new user
  const secret = await caClient.register({
    enrollmentID: 'testuser10@buyer1.internal',
    enrollmentSecret: 'testuser10-secret',
    role: 'client',
    affiliation: '',
    maxEnrollments: -1,
    attrs: [],
  }, adminUser);

  console.log('Register SUCCESS! Secret:', secret);
}

main().catch(e => console.error('ERROR:', e.message, e.stack));