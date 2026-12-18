// Coordinator-only actions that need Supabase's admin (secret) key.
// The secret key lives only in the Vercel environment variable SUPABASE_SERVICE_ROLE_KEY.
// It is never sent to the browser.
const crypto = require('crypto');

const ALPHABET = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789';
function tempPassword() {
  let p = '';
  for (let i = 0; i < 10; i++) p += ALPHABET[crypto.randomInt(ALPHABET.length)];
  return p;
}

function makeHandler(createClient, env) {
  return async function handler(req, res) {
    const send = (code, body) => { res.statusCode = code; res.setHeader('Content-Type', 'application/json'); res.setHeader('Cache-Control', 'no-store'); res.end(JSON.stringify(body)); };
    if (req.method !== 'POST') return send(405, { error: 'Use POST.' });
    const url = env.SUPABASE_URL || 'https://igwfdmtdquzkqfmcfrhm.supabase.co';
    const key = env.SUPABASE_SERVICE_ROLE_KEY;
    if (!key) return send(500, { error: 'The server is not set up yet: add SUPABASE_SERVICE_ROLE_KEY in Vercel, then redeploy.' });

    const token = String(req.headers.authorization || '').replace(/^Bearer\s+/i, '').trim();
    if (!token) return send(401, { error: 'Please sign in again.' });

    const admin = createClient(url, key, { auth: { autoRefreshToken: false, persistSession: false } });
    const { data: who, error: whoErr } = await admin.auth.getUser(token);
    if (whoErr || !who || !who.user) return send(401, { error: 'Your session has expired. Please sign in again.' });
    const { data: prof } = await admin.from('profiles').select('role').eq('id', who.user.id).single();
    if (!prof || prof.role !== 'coordinator') return send(403, { error: 'Only the coordinator can do this.' });

    let body = req.body;
    if (typeof body === 'string') { try { body = JSON.parse(body); } catch (e) { body = {}; } }
    body = body || {};

    if (body.action === 'reset_password') {
      if (!body.user_id) return send(400, { error: 'Missing user.' });
      const { data: target } = await admin.from('profiles').select('email').eq('id', body.user_id).single();
      if (!target) return send(404, { error: 'User not found.' });
      const password = tempPassword();
      const { error } = await admin.auth.admin.updateUserById(body.user_id, { password });
      if (error) return send(400, { error: error.message });
      return send(200, { email: target.email, password });
    }

    if (body.action === 'create_login') {
      if (!body.roll) return send(400, { error: 'Missing roll number.' });
      const { data: st } = await admin.from('students').select('roll,name,email,user_id').eq('roll', body.roll).single();
      if (!st) return send(404, { error: 'Student not found.' });
      if (st.user_id) return send(409, { error: 'This student already has a login.' });
      const email = String(st.email || '').trim();
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) return send(400, { error: 'This student has no valid email on record. Add one first.' });
      const password = tempPassword();
      const { data: created, error } = await admin.auth.admin.createUser({ email, password, email_confirm: true, user_metadata: { full_name: st.name } });
      if (error) return send(409, { error: /already|registered|exists/i.test(error.message) ? 'An account with this email already exists. Link it on the Users page instead.' : error.message });
      const uid = created.user.id;
      const a = await admin.from('profiles').update({ roll: st.roll }).eq('id', uid);
      const b = await admin.from('students').update({ user_id: uid }).eq('roll', st.roll);
      if (a.error || b.error) { await admin.auth.admin.deleteUser(uid); return send(500, { error: 'Could not link the new login. Nothing was created.' }); }
      return send(200, { email, password });
    }

    const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
    if (body.action === 'create_user') {
      const email = String(body.email || '').trim().toLowerCase(), name = String(body.full_name || '').trim().slice(0, 120), role = body.role;
      if (!EMAIL.test(email)) return send(400, { error: 'Enter a valid email address.' });
      if (!['student', 'trainer', 'coordinator'].includes(role)) return send(400, { error: 'Choose a role.' });
      let st = null;
      if (body.roll) {
        if (role !== 'student') return send(400, { error: 'Only a student account can be linked to a student record.' });
        const r = await admin.from('students').select('roll,user_id').eq('roll', body.roll).single(); st = r.data;
        if (!st) return send(404, { error: 'Student record not found.' });
        if (st.user_id) return send(409, { error: 'This student record already has a login.' });
      }
      const password = tempPassword();
      const { data: created, error } = await admin.auth.admin.createUser({ email, password, email_confirm: true, user_metadata: { full_name: name } });
      if (error) return send(409, { error: /already|registered|exists/i.test(error.message) ? 'An account with this email already exists.' : error.message });
      const uid = created.user.id;
      const a1 = await admin.from('profiles').update({ role, full_name: name || null, roll: st ? st.roll : null }).eq('id', uid);
      const b1 = st ? await admin.from('students').update({ user_id: uid }).eq('roll', st.roll) : {};
      if (a1.error || b1.error) { await admin.auth.admin.deleteUser(uid); return send(500, { error: 'Could not set up the new user. Nothing was created.' }); }
      return send(200, { email, password });
    }

    if (body.action === 'update_user') {
      if (!body.user_id) return send(400, { error: 'Missing user.' });
      const { data: target } = await admin.from('profiles').select('email,full_name').eq('id', body.user_id).single();
      if (!target) return send(404, { error: 'User not found.' });
      const email = String(body.email == null ? target.email : body.email).trim().toLowerCase(), name = String(body.full_name == null ? (target.full_name || '') : body.full_name).trim().slice(0, 120);
      if (email !== String(target.email || '').toLowerCase()) {
        if (!EMAIL.test(email)) return send(400, { error: 'Enter a valid email address.' });
        const { error } = await admin.auth.admin.updateUserById(body.user_id, { email, email_confirm: true });
        if (error) return send(409, { error: /already|registered|exists/i.test(error.message) ? 'Another account already uses this email.' : error.message });
      }
      const up = await admin.from('profiles').update({ email, full_name: name || null }).eq('id', body.user_id);
      if (up.error) return send(500, { error: 'Could not save the changes.' });
      return send(200, { ok: true });
    }

    if (body.action === 'delete_user') {
      if (!body.user_id) return send(400, { error: 'Missing user.' });
      if (body.user_id === who.user.id) return send(400, { error: 'You cannot delete your own account.' });
      const { data: target } = await admin.from('profiles').select('email').eq('id', body.user_id).single();
      if (!target) return send(404, { error: 'User not found.' });
      const { error } = await admin.auth.admin.deleteUser(body.user_id);
      if (error) return send(500, { error: error.message });
      return send(200, { ok: true });
    }

    return send(400, { error: 'Unknown action.' });
  };
}

module.exports = makeHandler(require('@supabase/supabase-js').createClient, process.env);
module.exports.makeHandler = makeHandler;
