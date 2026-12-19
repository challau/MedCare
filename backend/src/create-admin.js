import { createInterface } from 'node:readline/promises';
import { Writable } from 'node:stream';
import mongoose from 'mongoose';
import { registration } from './auth/validation.js';
import { newAccount } from './auth/accounts.js';
import { User } from './models/user.js';

// This local command only creates a fresh identity. It cannot promote an existing account.
async function readAdmin() {
  if (!process.stdin.isTTY) throw new Error('Interactive terminal required.');
  let hidden = false;
  const output = new Writable({
    write(chunk, _encoding, done) {
      if (!hidden) process.stdout.write(chunk);
      done();
    },
  });
  const terminal = createInterface({ input: process.stdin, output, terminal: true, historySize: 0 });
  async function secret(label) {
    process.stdout.write(label);
    hidden = true;
    try { return await terminal.question(''); }
    finally { hidden = false; process.stdout.write('\n'); }
  }
  try {
    const name = await terminal.question('Admin name: ');
    const email = await terminal.question('Admin email: ');
    const password = await secret('Password (at least 15 characters, up to 72 bytes): ');
    const repeated = await secret('Confirm password: ');
    if (password !== repeated) throw new Error('Passwords do not match.');
    const parsed = registration.safeParse({ name, email, password });
    if (!parsed.success) throw new Error('Check the name, email and password requirements.');
    return parsed.data;
  } finally {
    terminal.close();
  }
}

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in backend/.env first.');
  const input = await readAdmin();
  try {
    await mongoose.connect(process.env.MONGODB_URI, { serverSelectionTimeoutMS: 6000 });
    await User.init();
    const admin = await newAccount(input, 'admin');
    await admin.save();
    console.log('Administrator created.');
  } catch (err) {
    if (err.code === 11000) throw new Error('Email already in use. No account was changed.');
    throw new Error('Administrator creation failed. Check the database configuration.');
  } finally {
    await mongoose.disconnect();
  }
}

run().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
