import { execFileSync } from 'node:child_process';
import { chmodSync, existsSync, mkdirSync, readFileSync, renameSync, rmdirSync, statSync, writeFileSync } from 'node:fs';
import { createRequire } from 'node:module';
import { join } from 'node:path';

const site = process.env.LOGIN_SITE;
const host = process.env.LOGIN_HOST;
const accountHost = process.env.LOGIN_ACCOUNT_HOST;
const authDir = process.env.LOGIN_AUTH_DIR;
const [loginPath, homePath, copyPath] = process.env.LOGIN_PATHS.split(' ');

const { chromium } = createRequire(join(process.env.LOGIN_PLAYWRIGHT, 'package.json'))('playwright');
const origin = `${/^(localhost|127\.0\.0\.1)(:|$)/.test(host) ? 'http' : 'https'}://${host}`;
const stateFile = join(authDir, `${site}.json`);
const initFile = join(authDir, `${site}.init.js`);
const lockDir = join(authDir, `${accountHost.replace(/[^a-z0-9.-]/gi, '_')}.lock`);
const LOCK_STALE_MS = 10 * 60 * 1000;

function writePrivate(file, text) {
  writeFileSync(`${file}.new`, text, { mode: 0o600 });
  chmodSync(`${file}.new`, 0o600);
  renameSync(`${file}.new`, file);
}

function readField(field) {
  if (process.env.LOGIN_ACCOUNTS) {
    const file = join(process.env.LOGIN_ACCOUNTS, `${`${accountHost}.${field}`.replace(/[^A-Za-z0-9.-]/g, '_')}.cred`);
    return execFileSync('systemd-creds', ['decrypt', '--user', '--name=loop-login', file, '-'], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] });
  }
  const args = ['find-generic-password', '-s', `loop-login:${accountHost}`, '-a', field, '-w'];
  return execFileSync('security', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).replace(/\n$/, '');
}

function initScript(sessionStorage) {
  return `if (location.origin === ${JSON.stringify(origin)}) {
  for (const [key, value] of Object.entries(${JSON.stringify(sessionStorage)})) {
    if (sessionStorage.getItem(key) === null) sessionStorage.setItem(key, value);
  }
}
`;
}

function save(state, sessionStorage) {
  writePrivate(initFile, initScript(sessionStorage));
  writePrivate(stateFile, JSON.stringify(state));
  if (copyPath) writePrivate(copyPath, JSON.stringify(state));
}

async function takeLock() {
  for (;;) {
    try {
      mkdirSync(lockDir);
      process.on('exit', () => rmdirSync(lockDir));
      return;
    } catch {
      if (existsSync(lockDir) && Date.now() - statSync(lockDir).mtimeMs > LOCK_STALE_MS) rmdirSync(lockDir);
      await new Promise((resolve) => setTimeout(resolve, 500));
    }
  }
}

async function settle(page) {
  await page.waitForLoadState('networkidle', { timeout: 20_000 }).catch(() => undefined);
}

function passwordField(page) {
  return page.locator('input[type="password"]:visible').first();
}

async function isSignedIn(page) {
  await settle(page);
  if (new URL(page.url()).host !== host) return false;
  if (await passwordField(page).isVisible()) return false;
  return new URL(page.url()).pathname.startsWith(homePath);
}

function bounceToLogin(page) {
  const loginPathname = new URL(loginPath, origin).pathname;
  return new Promise((resolve) => {
    page.on('framenavigated', (frame) => {
      if (frame === page.mainFrame() && new URL(frame.url()).pathname === loginPathname) resolve();
    });
  });
}

function trackRefusedCalls(page) {
  const refused = new Set();
  page.on('response', (response) => {
    const request = response.request();
    if (!['xhr', 'fetch'].includes(request.resourceType())) return;
    const call = `${request.method()} ${response.url()}`;
    if (response.status() === 401) refused.add(call);
    else refused.delete(call);
  });
  return refused;
}

function trackAnswers(page) {
  const answers = [];
  const note = (request, outcome) => {
    if (['xhr', 'fetch'].includes(request.resourceType()) && request.method() === 'POST') answers.push(`${new URL(request.url()).pathname} ${outcome}`);
  };
  page.on('response', (response) => note(response.request(), response.status()));
  page.on('requestfailed', (request) => note(request, 'failed'));
  return answers;
}

async function homeOpens(page) {
  const refusedCalls = trackRefusedCalls(page);
  const response = await page.goto(origin + homePath, { timeout: 120_000 });
  if (response && response.status() >= 400) return false;
  return (await isSignedIn(page)) && refusedCalls.size === 0;
}

async function savedSessionWorks(browser) {
  if (!existsSync(stateFile) || !existsSync(initFile)) return false;
  const context = await browser.newContext({ storageState: stateFile });
  try {
    await context.addInitScript({ content: readFileSync(initFile, 'utf8') });
    const page = await context.newPage();
    return await Promise.race([bounceToLogin(page).then(() => false), homeOpens(page)]);
  } finally {
    await context.close();
  }
}

async function logIn(browser) {
  const context = await browser.newContext();
  const page = await context.newPage();
  await page.goto(origin + loginPath, { timeout: 120_000 });
  const password = passwordField(page);
  await password.waitFor({ timeout: 120_000 });
  if (new URL(page.url()).host !== host) throw new Error(`the login page is not on ${host}`);
  const username = page.locator('form input[type="email"]:visible, form input[type="text"]:visible, form input:not([type]):visible').first();
  await username.fill(readField('username'));
  await password.fill(readField('password'));
  const answers = trackAnswers(page);
  await password.press('Enter');
  await password.waitFor({ state: 'hidden', timeout: 30_000 }).catch(() => {
    throw new Error(`the site did not accept the account (${answers.slice(0, 5).join(', ') || 'the form sent nothing'})`);
  });
  await page.getByText(/^later$/i).click({ timeout: 5_000 }).catch(() => undefined);
  await page.goto(origin + homePath);
  if (!(await isSignedIn(page))) throw new Error(`${homePath} did not open after the login`);
  const sessionStorage = await page.evaluate(() => ({ ...window.sessionStorage }));
  save(await context.storageState(), sessionStorage);
  await context.close();
}

function safeMessage(error) {
  return /^(the site did not|the login page is not|\S+ did not open)/.test(error.message) ? error.message : 'the login page did not answer as expected';
}

mkdirSync(authDir, { recursive: true, mode: 0o700 });
chmodSync(authDir, 0o700);
await takeLock();
const browser = await chromium.launch({ headless: true });
try {
  if (await savedSessionWorks(browser)) {
    console.log(`${site}: session reused, no login`);
  } else {
    await logIn(browser);
    console.log(`${site}: logged in, session saved`);
  }
} catch (error) {
  console.error(`loop-login: ${safeMessage(error)}`);
  process.exitCode = 1;
} finally {
  await browser.close();
}
