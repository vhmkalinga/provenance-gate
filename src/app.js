import { createServer } from 'node:http';

// A deliberately small service: the subject of this project is the pipeline
// and the admission policy, not the workload.
export function createApp({ version = 'dev', commit = 'unknown' } = {}) {
  return createServer((req, res) => {
    const send = (status, body) => {
      res.writeHead(status, { 'content-type': 'application/json', 'cache-control': 'no-store' });
      res.end(JSON.stringify(body));
    };

    if (req.method !== 'GET') return send(405, { error: 'method not allowed' });

    const { pathname } = new URL(req.url, 'http://localhost');
    switch (pathname) {
      case '/':
        return send(200, { service: 'provenance-gate', version, commit, message: 'This pod passed signature, CVE and provenance checks.' });
      case '/healthz':
        return send(200, { status: 'ok' });
      default:
        return send(404, { error: 'not found' });
    }
  });
}
