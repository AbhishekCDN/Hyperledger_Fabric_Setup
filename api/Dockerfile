FROM node:20-slim

RUN apt-get update && apt-get install -y \
    bash curl python3 make g++ \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY package*.json ./

# Container ke andar fresh install karo — native modules rebuild honge
RUN npm install --only=production

COPY . .

# Native modules rebuild karo container architecture ke liye
RUN npm rebuild better-sqlite3

EXPOSE 3000

HEALTHCHECK --interval=30s --timeout=10s --start-period=15s --retries=3 \
  CMD curl -f http://localhost:3000/health || exit 1

CMD ["node", "server.js"]
