// // 'use strict'

// // const express    = require('express')
// // const cors       = require('cors')
// // const app        = express()

// // const identityRoutes    = require('./routes/identity.routes')
// // const buyerRoutes       = require('./routes/buyer.routes')
// // const transactionRoutes = require('./routes/transaction.routes')
// // const chaincodeRoutes   = require('./routes/chaincode.routes')
// // const errorMiddleware   = require('./middleware/error.middleware')

// // app.use(cors())
// // app.use(express.json())

// // // ── Routes ────────────────────────────────────────────────────
// // app.use('/api/identities',   identityRoutes)
// // app.use('/api/buyers',       buyerRoutes)
// // app.use('/api/transactions', transactionRoutes)
// // app.use('/api/chaincode',    chaincodeRoutes)

// // // ── Health check ──────────────────────────────────────────────
// // app.get('/health', (req, res) => res.json({ status: 'OK' }))

// // // ── Error handler ─────────────────────────────────────────────
// // app.use(errorMiddleware)

// // module.exports = app


// 'use strict'

// const express = require('express')
// const cors    = require('cors')
// const path    = require('path')
// const app     = express()

// // ── Init DB (pehle load karo) ─────────────────────────────
// require('../src/db')

// const { router: adminRoutes } = require('./routes/admin.routes')
// const identityRoutes          = require('./routes/identity.routes')   // apna updated wala rename karke
// const buyerRoutes             = require('./routes/buyer.routes')       // apna updated wala rename karke
// const transactionRoutes       = require('./routes/transaction.routes')
// const chaincodeRoutes         = require('./routes/chaincode.routes')   // apna updated wala rename karke
// const errorMiddleware         = require('./middleware/error.middleware')
// const { bootstrapAdminIdentities } = require('./fabric/wallet')
// bootstrapAdminIdentities()
// app.use(cors())
// app.use(express.json())

// // ── Serve frontend ────────────────────────────────────────
// app.use(express.static(path.join(__dirname, 'public')))

// // ── Routes ────────────────────────────────────────────────
// app.use('/api/admin',        adminRoutes)
// app.use('/api/identities',   identityRoutes)
// app.use('/api/buyers',       buyerRoutes)
// app.use('/api/transactions', transactionRoutes)
// app.use('/api/chaincode',    chaincodeRoutes)

// // ── Health ────────────────────────────────────────────────
// app.get('/health', (req, res) => res.json({ status: 'OK' }))

// // ── Root → login ──────────────────────────────────────────
// app.get('/', (req, res) => res.redirect('/login.html'))

// app.use(errorMiddleware)

// module.exports = app




'use strict'

const express = require('express')
const cors    = require('cors')
const path    = require('path')
const app     = express()

// ── Init DB ───────────────────────────────────────────────────
require('../src/db')

const { router: adminRoutes } = require('./routes/admin.routes')
const identityRoutes          = require('./routes/identity.routes')
const buyerRoutes             = require('./routes/buyer.routes')
const channelRoutes           = require('./routes/channel.routes')   // ✅ NAYA
const transactionRoutes       = require('./routes/transaction.routes')
const chaincodeRoutes         = require('./routes/chaincode.routes')
const errorMiddleware         = require('./middleware/error.middleware')

const { bootstrapAdminIdentities } = require('./fabric/wallet')
bootstrapAdminIdentities()

app.use(cors())
app.use(express.json())

// ── Serve frontend ────────────────────────────────────────────
app.use(express.static(path.join(__dirname, 'public')))

// ── Routes ────────────────────────────────────────────────────
app.use('/api/admin',        adminRoutes)
app.use('/api/identities',   identityRoutes)
app.use('/api/buyers',       buyerRoutes)
app.use('/api/channels',     channelRoutes)   // ✅ NAYA
app.use('/api/transactions', transactionRoutes)
app.use('/api/chaincode',    chaincodeRoutes)

// ── Health ────────────────────────────────────────────────────
app.get('/health', (req, res) => res.json({ status: 'OK' }))

// ── Root → login ──────────────────────────────────────────────
app.get('/', (req, res) => res.redirect('/login.html'))

app.use(errorMiddleware)

module.exports = app