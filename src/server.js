import { createApp } from './app.js';

const port = Number(process.env.PORT ?? 8080);
const server = createApp({ version: process.env.APP_VERSION, commit: process.env.GIT_SHA });

server.listen(port, () => console.log(JSON.stringify({ msg: 'listening', port })));

for (const signal of ['SIGTERM', 'SIGINT']) {
  process.on(signal, () => server.close(() => process.exit(0)));
}
