// Sends Reading Log's push notifications. Paste into a Cloudflare Worker.
//
// Variables: FIREBASE_PROJECT, APNS_KEY_ID, APPLE_TEAM_ID
// Secrets:   APNS_KEY (the whole .p8 file), FCM_SERVICE_ACCOUNT (the whole JSON file)
//
// The app calls POST / with its Firebase sign-in as the bearer token and
// {"room": "...", "kind": "finished", "to": "<member, optional>", "name": "<sender, optional>"}.
// Only these fixed messages can be sent, with the sender's name in them, and only to
// members of a room the caller can read. The name is not stored.

const MESSAGES = {
  finished: (name) => `${name || 'Someone in your group'} finished a book`,
  started: (name) => `${name || 'Someone in your group'} started a book`,
  reaction: (name) => `${name || 'Someone'} reacted to your reading`,
  nudge: (name) => `${name || 'Someone'} is nudging you to read`,
  note: (name) => (name ? `${name} added a note to your buddy read` : 'There is a new note in your buddy read'),
  buddy: (name) => (name ? `${name} invited you to a buddy read` : 'You have been invited to a buddy read'),
};
const BUNDLE = 'com.rainmaker07.readinglog';

export default {
  async fetch(request, env) {
    if (request.method !== 'POST') return new Response('Reading Log push', { status: 200 });
    const token = (request.headers.get('Authorization') || '').replace(/^Bearer /, '');
    let body;
    try { body = await request.json(); } catch { return new Response('Bad request', { status: 400 }); }
    const { room, kind, to, name } = body || {};
    // One short line, whatever was sent.
    const sender = typeof name === 'string' ? [...name.replace(/\p{C}+/gu, ' ').trim()].slice(0, 30).join('') : '';
    if (!token || !/^[A-Za-z0-9_-]{8,100}$/.test(room || '') || !Object.hasOwn(MESSAGES, kind)) {
      return new Response('Bad request', { status: 400 });
    }

    // Firestore checks the sign-in and the rules, so a successful answer proves both.
    const list = await fetch(
      `https://firestore.googleapis.com/v1/projects/${env.FIREBASE_PROJECT}/databases/(default)/documents/rooms/${room}/members?pageSize=50`,
      { headers: { Authorization: `Bearer ${token}` } });
    if (!list.ok) return new Response('Not allowed', { status: 403 });
    const me = JSON.parse(atob(token.split('.')[1].replace(/-/g, '+').replace(/_/g, '/'))).sub;
    const members = ((await list.json()).documents || []).map((d) => ({
      id: d.name.split('/').pop(),
      push: d.fields?.push?.stringValue,
      platform: d.fields?.platform?.stringValue,
    }));
    // Only someone who is in the room may notify it.
    if (!members.some((m) => m.id === me)) return new Response('Not allowed', { status: 403 });

    const text = MESSAGES[kind](sender);
    const others = members.filter((m) => m.id !== me && m.push && (!to || m.id === to));
    const results = await Promise.allSettled(others.map((m) =>
      m.platform === 'android' ? sendAndroid(env, m.push, text) : sendApple(env, m.push, text)));
    const sent = results.filter((r) => r.status === 'fulfilled' && r.value).length;
    return Response.json({ sent, of: others.length });
  },
};

// Apple refuses a sender whose token changes too often, so one is used for a while. It is good for an hour.
let apple = null;

function appleToken(env) {
  const id = `${env.APPLE_TEAM_ID} ${env.APNS_KEY_ID}`;
  if (!apple || apple.id !== id || now() - apple.made >= 2400) {
    const made = now();
    apple = {
      id, made,
      // The promise is kept, so that people being sent to at once share it.
      token: sign({ alg: 'ES256', kid: env.APNS_KEY_ID }, { iss: env.APPLE_TEAM_ID, iat: made },
        env.APNS_KEY, { name: 'ECDSA', namedCurve: 'P-256' }, { name: 'ECDSA', hash: 'SHA-256' }),
    };
    // A failure is not kept.
    apple.token.catch(() => { apple = null; });
  }
  return apple.token;
}

async function sendApple(env, device, text) {
  if (!/^[0-9a-f]{64,200}$/i.test(device)) return false;
  const jwt = await appleToken(env);
  const reply = await fetch(`https://api.push.apple.com/3/device/${device}`, {
    method: 'POST',
    headers: { authorization: `bearer ${jwt}`, 'apns-topic': BUNDLE, 'apns-push-type': 'alert' },
    body: JSON.stringify({ aps: { alert: { title: 'Reading Log', body: text }, sound: 'default' }, together: true }),
  });
  return reply.ok;
}

async function sendAndroid(env, device, text) {
  const account = JSON.parse(env.FCM_SERVICE_ACCOUNT);
  const assertion = await sign({ alg: 'RS256', typ: 'JWT' }, {
    iss: account.client_email, scope: 'https://www.googleapis.com/auth/firebase.messaging',
    aud: 'https://oauth2.googleapis.com/token', iat: now(), exp: now() + 3600,
  }, account.private_key, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, { name: 'RSASSA-PKCS1-v1_5' });
  const granted = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    body: new URLSearchParams({ grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer', assertion }),
  });
  if (!granted.ok) return false;
  const reply = await fetch(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${(await granted.json()).access_token}` },
    body: JSON.stringify({ message: { token: device, notification: { title: 'Reading Log', body: text }, data: { together: '1' } } }),
  });
  return reply.ok;
}

const now = () => Math.floor(Date.now() / 1000);

function encode(bytes) {
  return btoa(String.fromCharCode(...new Uint8Array(bytes))).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

async function sign(header, claims, pem, importing, signing) {
  const der = Uint8Array.from(atob(pem.replace(/-----[^-]+-----|\s|\\n/g, '')), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey('pkcs8', der, importing, false, ['sign']);
  const text = new TextEncoder();
  const head = encode(text.encode(JSON.stringify(header))) + '.' + encode(text.encode(JSON.stringify(claims)));
  return head + '.' + encode(await crypto.subtle.sign(signing, key, text.encode(head)));
}
