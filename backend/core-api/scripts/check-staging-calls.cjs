// Run with node --env-file=../../.env.staging.local from backend/core-api.
const assert = require('node:assert/strict');
const { spawn } = require('node:child_process');
const { readFileSync } = require('node:fs');
const path = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');
const { PrismaClient } = require('@prisma/client');
const db = new PrismaClient();
const core = 'http://127.0.0.1:34894';
const engine = 'http://127.0.0.1:34895';
const children = [];

async function api(base, route, method, token, body, expected = 200) {
  const response = await fetch(base + route, { method, headers: {
    'Content-Type': 'application/json', ...(token && { Authorization: 'Bearer ' + token }),
  }, body: body && JSON.stringify(body) });
  const data = await response.json();
  assert.equal(response.status, expected, method + ' ' + route + ' returned ' + response.status +
    ' ' + (data.error?.message || data.detail || ''));
  return data.data ?? data;
}
async function boot(cmd, args, options, url) {
  const service = spawn(cmd, args, { ...options, stdio: 'ignore' });
  children.push(service);
  for (let i = 0; i < 90 && service.exitCode === null; i++) {
    try { if ((await fetch(url + '/readyz')).ok) return; } catch {}
    await delay(500);
  }
  throw Error('Failed to start ' + url);
}
async function run() {
  assert.equal(new URL(process.env.DATABASE_URL).hostname.split('.')[0], 'ep-curly-forest-a1x7ra89-pooler');
  const local = require('dotenv').parse(readFileSync('../../.env.local'));
  const env = { ...process.env, ALLOWED_ORIGINS: 'http://127.0.0.1:34893' };
  await boot(process.execPath, ['dist/server.js'], { env: { ...env, HOST: '127.0.0.1', PORT: '34894' } }, core);
  await boot('python', ['-m','uvicorn','main:app','--host','127.0.0.1','--port','34895'], {
    cwd: path.resolve('../session-engine'), env: { ...env, APP_ENV: 'production',
      P1_BASE_URL: core, VIDEO_PROVIDER: 'agora', AGORA_APP_ID: local.AGORA_APP_ID,
      AGORA_APP_CERTIFICATE: local.AGORA_APP_CERTIFICATE },
  }, engine);
  const call = (route, method, token, body, expected) => api(core + '/api/v1', route, method, token, body, expected);
  const accounts = {};
  for (const role of ['ADMIN','MENTOR','STUDENT1','STUDENT2']) {
    accounts[role] = await call('/auth/login','POST',null,{email:env['STAGING_'+role+'_EMAIL'],password:env['STAGING_'+role+'_PASSWORD']});
  }
  const { ADMIN: admin, MENTOR: mentor, STUDENT1: first, STUDENT2: second } = accounts;
  const {course, review} = await call('/mentor/submit-course','POST',mentor.accessToken,{
    title:'Video rehearsal', description:'Staging video verification course', subject:'Mathematics',
    price:0, lessons:[{title:'Orientation',content:'Practice learning together.'}]},201);
  await call('/mentor/'+review.id+'/approve','PATCH',admin.accessToken,{});
  await call('/mentor/COURSE/'+course.id+'/publish','POST',mentor.accessToken,{});
  const requestPath = '/workspace/courses/' + course.id + '/call-request';
  await call(requestPath,'POST',second.accessToken,{},404);
  await call('/courses/'+course.id+'/enroll','POST',first.accessToken,{},201);
  await call('/courses/'+course.id+'/enroll','POST',first.accessToken,{},201);
  const progress = await call('/courses/'+course.id+'/lessons/'+course.lessons[0].id+'/progress','PATCH',first.accessToken,{completed:true});
  assert.ok(progress.completedAt);
  const note = await call('/workspace/notes','POST',mentor.accessToken,{title:'Course outline',
    filename:'outline.txt',base64:Buffer.from('Review the first lesson').toString('base64')},201);
  const file = await call('/workspace/notes/'+note.id,'GET',first.accessToken);
  assert.equal(Buffer.from(file.base64,'base64').toString(),'Review the first lesson');
  const conversation = await call('/conversations','POST',first.accessToken,{participantIds:[mentor.user.id]},201);
  const messages = '/conversations/'+conversation.id+'/messages';
  const sent = await call(messages,'POST',first.accessToken,{content:'Can we review the first lesson?'},201);
  assert.ok((await call(messages,'GET',mentor.accessToken)).some(m=>m.id===sent.id));
  console.log('Course publishing, enrollment, lesson completion, note download and cross-account chat passed.');
  await call(requestPath,'POST',first.accessToken,{});
  const requests = await call('/workspace/call-requests','GET',mentor.accessToken);
  const enrollment = await db.courseEnrollment.findUniqueOrThrow({where:{courseId_learnerId:{courseId:course.id,learnerId:first.user.id}}});
  assert.ok(requests.some(r=>r.id === enrollment.id));
  const invitePath = '/workspace/call-requests/'+enrollment.id+'/invite';
  const priv = await call(invitePath,'POST',mentor.accessToken,{},201);
  await call(invitePath,'POST',mentor.accessToken,{},404);
  const mine = await call('/sessions/mine','GET',first.accessToken);
  assert.ok(mine.some(s=>s.id === priv.id && s.sessionType === 'ONE_ON_ONE'));
  const inbox = await call('/notifications','GET',first.accessToken);
  assert.equal(inbox.filter(n=>n.data?.courseId===course.id && n.title==='Course enrollment confirmed').length,1);
  const invitation = inbox.find(n=>n.data?.sessionId===priv.id);
  assert.ok(invitation && !invitation.isRead);
  await call('/notifications/'+invitation.id+'/read','PATCH',first.accessToken,{});
  assert.ok((await call('/notifications','GET',first.accessToken)).find(n=>n.id===invitation.id).isRead);
  console.log('Enrollment and invitation inbox delivery and persisted read status passed.');
  const group = await call('/workspace/classes','POST',mentor.accessToken,{title:'Group video rehearsal',
    subject:'Mathematics',scheduledAt:new Date(Date.now()+120000).toISOString(),durationMinutes:30},201);
  await call('/workspace/classes/'+group.id+'/approve','POST',admin.accessToken,{});
  for(const student of [first,second]) await call('/sessions/'+group.id+'/book','POST',student.accessToken,{});
  const credential = (id, user) => api(engine,'/sessions/'+id+'/video-token','POST',user.accessToken,{});
  const settled = await Promise.allSettled([credential(priv.id,second)]);
  assert.equal(settled[0].status,'rejected');
  assert.match(settled[0].reason.message,/returned (401|403|404)/);
  for(const [room, users] of [[priv,[mentor,first]],[group,[mentor,first,second]]]) {
    const creds = await Promise.all(users.map(user=>credential(room.id,user)));
    assert.equal(new Set(creds.map(c=>c.channel_name)).size,1);
    assert.equal(new Set(creds.map(c=>c.uid)).size,users.length);
    assert.ok(creds.every(c=>c.app_id === local.AGORA_APP_ID && c.token.startsWith('006') && c.expires_at>Date.now()/1000));
    console.log(users.length+' participants authorized with signed Agora credentials for '+room.id);
  }
  console.log('Course request, invitation, notification, private and group admission passed.');
  if (process.argv.includes('--browser')) {
    const browser = spawn('python',[path.join(__dirname,'verify-call-media.py')],{stdio:['pipe','inherit','inherit']});
    browser.stdin.end(JSON.stringify({private:priv.id,group:group.id, users:[mentor,first,second].map(u=>u.accessToken)}));
    const [code] = await require('node:events').once(browser,'exit');
    assert.equal(code,0,'Browser media verification');
  }
}
run().catch(e=>{console.error(e.message);process.exitCode=1}).finally(async()=>{
  for(const service of children) service.kill();
  await db.$disconnect();
});
