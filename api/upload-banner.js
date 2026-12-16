import crypto from 'node:crypto';

function timingSafeMatch(provided, expected) {
  if (typeof provided !== 'string' || typeof expected !== 'string') {
    return false;
  }
  const a = Buffer.from(provided, 'utf8');
  const b = Buffer.from(expected, 'utf8');
  if (a.length !== b.length || a.length === 0) {
    return false;
  }
  return crypto.timingSafeEqual(a, b);
}

export default async function handler(req, res) {
  res.setHeader('Cache-Control', 'no-store');

  if (req.method === 'OPTIONS') {
    return res.status(200).end();
  }

  if (req.method !== 'GET' && req.method !== 'POST') {
    return res.status(405).json({
      success: false,
      error: 'Method Not Allowed. Use GET or POST.',
    });
  }

  const expectedSecret = process.env.UPLOAD_SECRET;
  const rawSecretHeader = req.headers['x-upload-secret'];
  const incomingSecret = Array.isArray(rawSecretHeader)
    ? rawSecretHeader[0]
    : rawSecretHeader;

  if (!expectedSecret) {
    return res.status(500).json({
      success: false,
      error: 'Server configuration error: UPLOAD_SECRET is not configured.',
    });
  }

  if (!timingSafeMatch(incomingSecret, expectedSecret)) {
    return res.status(401).json({
      success: false,
      error: 'Unauthorized',
    });
  }

  const token = process.env.GITHUB_TOKEN;
  const owner = process.env.GITHUB_OWNER;
  const repo = process.env.GITHUB_REPO;

  if (!token || !owner || !repo) {
    return res.status(500).json({
      success: false,
      error:
        'Server configuration error: GITHUB_TOKEN, GITHUB_OWNER, or GITHUB_REPO is missing.',
    });
  }

  return res.status(200).json({
    success: true,
    token,
    owner,
    repo,
  });
}
