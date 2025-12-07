require('dotenv').config();
const express = require('express');
const cors = require('cors');
const nodemailer = require('nodemailer');
const { createClient } = require('@supabase/supabase-js');

const app = express();
app.use(cors());
app.use(express.json());

// Load env vars
const SUPABASE_URL = process.env.SUPABASE_URL;
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY;
const SMTP_HOST = process.env.SMTP_HOST;
const SMTP_PORT = process.env.SMTP_PORT || 587;
const SMTP_USER = process.env.SMTP_USER;
const SMTP_PASS = process.env.SMTP_PASS;
const MAIL_FROM = process.env.MAIL_FROM || 'zynk3d@gmail.com';

if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
  console.error('Missing SUPABASE config - please set SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in server/.env');
  process.exit(1);
}

const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

// nodemailer transporter
const transporter = nodemailer.createTransport({
  host: SMTP_HOST,
  port: Number(SMTP_PORT),
  secure: Number(SMTP_PORT) === 465,
  auth: {
    user: SMTP_USER,
    pass: SMTP_PASS,
  },
});

// Helper: generate OTP
function generateOtp() {
  return Math.floor(100000 + Math.random() * 900000).toString();
}

// Health-check root (GET /api will return a small message)
app.get('/api', (req, res) => {
  res.json({ ok: true, message: 'Zynk auth backend is running' });
});

// Signup: create OTP and send email
app.post('/api/signup', async (req, res) => {
  const { username, email, password } = req.body || {};
  if (!username || !email || !password) return res.status(400).json({ error: 'Missing fields' });

  try {
    // Check username uniqueness in profiles table
    const { data: rows } = await supabase.from('profiles').select('id').eq('username', username).limit(1);
    if (rows && rows.length > 0) {
      return res.status(400).json({ error: 'Username already taken' });
    }

    // Check if a user with this email already exists using admin.listUsers (service role)
    const { data: listData, error: listError } = await supabase.auth.admin.listUsers();
    if (listError) {
      console.warn('listUsers error (non-fatal):', listError.message);
    } else if (Array.isArray(listData?.users)) {
      const found = listData.users.find((u) => (u.email || '').toLowerCase() === email.toLowerCase());
      if (found) {
        return res.status(400).json({ error: 'Email already registered' });
      }
    }

    // create OTP record in table email_otps
    const otp = generateOtp();
    const expiry = new Date(Date.now() + 15 * 60 * 1000).toISOString(); // 15 min
    await supabase.from('email_otps').insert([{ email, username, password_hash: password, otp, expires_at: expiry }]);

    // send email
    const mail = {
      from: MAIL_FROM,
      to: email,
      subject: 'Zynk email verification code',
      text: `Your Zynk verification code is: ${otp}. It expires in 15 minutes.`,
      html: `<p>Your Zynk verification code is: <strong>${otp}</strong>.</p><p>It expires in 15 minutes.</p>`,
    };

    await transporter.sendMail(mail);
    return res.json({ ok: true });
  } catch (err) {
    console.error('Signup error:', err);
    return res.status(500).json({ error: 'Server error' });
  }
});

// Verify OTP and create Supabase user using service role
app.post('/api/verify', async (req, res) => {
  const { email, otp } = req.body || {};
  if (!email || !otp) return res.status(400).json({ error: 'Missing fields' });

  try {
    // fetch OTP row
    const { data } = await supabase
      .from('email_otps')
      .select('*')
      .eq('email', email)
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();

    if (!data) return res.status(400).json({ error: 'No OTP found' });

    if (data.otp !== otp) return res.status(400).json({ error: 'Invalid code' });
    if (new Date(data.expires_at) < new Date()) return res.status(400).json({ error: 'Code expired' });

    // create user in Supabase auth using admin API (service role)
    const username = data.username;
    const password = data.password_hash; // NOTE: demo only; see security note below

    const { data: userData, error: createError } = await supabase.auth.admin.createUser({
      email,
      password,
      email_confirm: true,
      user_metadata: { username },
    });

    if (createError) {
      console.error('createUser error:', createError);
      return res.status(500).json({ error: createError.message || 'Unable to create user' });
    }

    // insert into profiles table for username->email lookup (if you use it)
    try {
      await supabase.from('profiles').insert([{ id: userData.user.id, username, email }]);
    } catch (e) {
      console.warn('profiles insert warning:', e);
    }

    // delete OTP row(s) for this email
    await supabase.from('email_otps').delete().eq('email', email);

    return res.json({ ok: true });
  } catch (err) {
    console.error('Verify error:', err);
    return res.status(500).json({ error: 'Server error' });
  }
});

// Delete account (admin) - expects email in body
app.post('/api/delete-account', async (req, res) => {
  const { email } = req.body || {};
  if (!email) return res.status(400).json({ error: 'Missing email' });

  try {
    // get users and find the one with matching email
    const { data: listData, error: listError } = await supabase.auth.admin.listUsers();
    if (listError) {
      console.error('listUsers error:', listError);
      return res.status(500).json({ error: 'Unable to list users' });
    }

    const found = (listData.users || []).find((u) => (u.email || '').toLowerCase() === email.toLowerCase());
    if (!found) return res.status(400).json({ error: 'User not found' });

    const userId = found.id;
    const { error: delErr } = await supabase.auth.admin.deleteUser(userId);
    if (delErr) return res.status(500).json({ error: delErr.message });

    // remove profile row if exists
    await supabase.from('profiles').delete().eq('id', userId);

    return res.json({ ok: true });
  } catch (err) {
    console.error('Delete account error:', err);
    return res.status(500).json({ error: 'Server error' });
  }
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => console.log(`Server listening on ${PORT}`));