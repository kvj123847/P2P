// Run from backend/core-api after building, with node --env-file=../../.env.staging.local.
const assert = require('node:assert/strict');
const { randomBytes, randomUUID } = require('node:crypto');
const { spawn } = require('node:child_process');
const { once } = require('node:events');
const { setTimeout: delay } = require('node:timers/promises');

const port = 34892;
const origin = 'http://127.0.0.1:' + port;

async function request(path, method, token, body, status = 200) {
  const response = await fetch(origin + '/api/v1' + path, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token && { Authorization: 'Bearer ' + token }) },
    body: body === undefined ? undefined : JSON.stringify(body),
  });
  assert.equal(response.status, status, method + ' ' + path + ' returned ' + response.status);
  return (await response.json()).data;
}

async function login(email, password) {
  const auth = await request('/auth/login', 'POST', null, { email, password });
  assert.equal(auth.user.email, email);
  return auth;
}

function loginFixture(role) {
  return login(process.env['STAGING_' + role + '_EMAIL'], process.env['STAGING_' + role + '_PASSWORD']);
}

async function run() {
  assert.equal(new URL(process.env.DATABASE_URL).hostname.split('.')[0], 'ep-curly-forest-a1x7ra89-pooler');
  // Refuse to use another process that happens to occupy the test port.
  const probe = require('node:net').createServer();
  probe.listen(port, '127.0.0.1');
  await once(probe, 'listening');
  await new Promise(resolve => probe.close(resolve));
  const server = spawn(process.execPath, ['dist/server.js'], {
    env: { ...process.env, HOST: '127.0.0.1', PORT: String(port) }, stdio: 'ignore',
  });
  try {
    let ready = false;
    for (let i = 0; i < 60 && server.exitCode === null; i++) {
      try { ready = (await fetch(origin + '/readyz')).ok; } catch {}
      if (ready) break;
      await delay(500);
    }
    assert.ok(ready, 'Core API readiness');
    const admin = (await loginFixture('ADMIN')).accessToken;
    await loginFixture('MENTOR');
    const students = await Promise.all(['STUDENT1', 'STUDENT2'].map(loginFixture));
    console.log('Four staging accounts signed in.');
    const email = 'mentor-' + randomUUID() + '@booking.example';
    const password = randomBytes(24).toString('hex');
    await request('/workspace/mentors', 'POST', admin, {
      firstName: 'Booking', lastName: 'Mentor', bio: 'Staging booking check',
      subjects: ['Mathematics'], ageTier: 'COLLEGE', email, password,
    }, 201);
    const mentor = (await login(email, password)).accessToken;
    const slot = await request('/workspace/classes', 'POST', mentor, {
      title: 'Staging booking rehearsal', subject: 'Mathematics', durationMinutes: 45,
      scheduledAt: new Date(Date.now() + 86400000).toISOString(),
    }, 201);
    const path = '/sessions/' + slot.id + '/book';
    const visible = async token => (await request('/workspace/classes', 'GET', token)).some(row => row.id === slot.id);
    for (const student of students) assert.equal(await visible(student.accessToken), false);
    console.log('Admin created mentor; mentor scheduled class; pending class hidden from both students.');
    await request('/workspace/classes/' + slot.id + '/approve', 'POST', admin);
    const bookings = [];
    for (const student of students) {
      assert.equal(await visible(student.accessToken), true);
      const { booking } = await request(path, 'POST', student.accessToken);
      assert.equal(booking.status, 'CONFIRMED');
      assert.ok(booking.bookingId);
      bookings.push(booking.bookingId);
    }
    assert.notEqual(bookings[0], bookings[1]);
    assert.equal((await request(path, 'POST', students[0].accessToken)).booking.bookingId, bookings[0]);
    console.log('Approved class visible; two confirmed bookings; duplicate returned original booking.');
    for (const [i, student] of students.entries()) {
      await request('/auth/logout', 'POST', student.accessToken, { refreshToken: student.refreshToken });
      const fresh = await loginFixture('STUDENT' + (i + 1));
      const mine = await request('/sessions/mine', 'GET', fresh.accessToken);
      assert.deepEqual(mine.filter(row => row.id === slot.id).map(row => row.bookingId), [bookings[i]]);
    }
    console.log('Both students signed back in and found exactly one matching booking. Class ID:', slot.id);
    const edited = {title: 'Rescheduled rehearsal', subject: 'Mathematics', durationMinutes: 45,
      scheduledAt: new Date(Date.now() + 86400000 * 2).toISOString()};
    await request('/workspace/classes/' + slot.id, 'PATCH', mentor, edited);
    await request('/workspace/classes/' + slot.id, 'DELETE', mentor);
    for (const student of ['STUDENT1','STUDENT2']) {
      const fresh = await loginFixture(student);
      const inbox = await request('/notifications','GET',fresh.accessToken);
      const titles = inbox.filter(n=>n.data?.sessionId===slot.id).map(n=>n.title);
      for(const title of ['Class booking confirmed','Class updated','Class cancelled']) {
        assert.equal(titles.filter(t=>t===title).length,1);
      }
    }
    console.log('Booking, class update and cancellation notifications persisted for both learners.');
  } finally {
    server.kill();
  }
}

run().catch(error => { console.error(error.message); process.exitCode = 1; });
