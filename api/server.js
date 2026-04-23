'use strict'

require('dotenv').config()
const app  = require('./src/app')
const PORT = process.env.PORT || 3000

app.listen(PORT, () => {
    console.log(`
╔══════════════════════════════════════════╗
║   RGL Fabric API Server Started          ║
║   Port    : ${PORT}                          ║
║   Health  : http://localhost:${PORT}/health  ║
╚══════════════════════════════════════════╝
    `)
})
