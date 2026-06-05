FROM node:22-alpine AS runner

WORKDIR /app

RUN npm init -y >/dev/null 2>&1 && npm install express >/dev/null 2>&1
RUN cat > server.js <<'APP'

const express = require('express');
const app = express();
const port = process.env.APP_PORT || 3000;
app.get('/', (req, res) => res.send('App is live on VPS.'));
app.get('/health', (req, res) => res.json({ ok: true }));
app.listen(port, () => console.log(`app listening on ${port}`));
APP

EXPOSE 3000

CMD ["node", "server.js"]