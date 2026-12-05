import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { appendFileSync, readFileSync, writeFileSync } from 'node:fs';
import { setTimeout as delay } from 'node:timers/promises';

const {
  OPERATION: operation,
  FIREBASE_PROJECT_ID: project,
  FIREBASE_HOSTING_SITE: site,
  FIREBASE_ACCESS_TOKEN: token,
  WEB_PR: pr,
  GITHUB_OUTPUT: output,
  GITHUB_STEP_SUMMARY: summary,
} = process.env;

assert(['live', 'preview', 'delete'].includes(operation));
assert.match(project ?? '', /^[a-z][a-z0-9-]{4,28}[a-z0-9]$/);
assert.match(site ?? '', /^[a-z0-9][a-z0-9-]{0,61}[a-z0-9]$/);
assert(token, 'Firebase access token is missing');
if (operation !== 'live') assert.match(pr ?? '', /^[1-9][0-9]*$/);

const channel = operation === 'live' ? 'live' : `pr-${pr}`;
const api = `https://firebasehosting.googleapis.com/v1beta1/sites/${site}/channels/${channel}`;

async function channelRequest(method, options = {}) {
  const response = await fetch(api + (options.query ?? ''), {
    method,
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    body: options.body ? JSON.stringify(options.body) : undefined,
    signal: AbortSignal.timeout(15_000),
  });
  if (response.status === 404 && options.allowMissing) return null;
  assert(response.ok, `Firebase Hosting channel ${method} failed with HTTP ${response.status}`);
  return await response.json();
}

function verifyChannelUrl(value) {
  const url = new URL(value);
  const validHost = operation === 'live' ? url.hostname === `${site}.web.app` :
    url.hostname.startsWith(`${site}--${channel}-`) && url.hostname.endsWith('.web.app');
  assert(url.protocol === 'https:' && validHost && url.pathname === '/' &&
    !url.port && !url.username && !url.password && !url.search && !url.hash, 'Unexpected Firebase channel URL');
  return url.origin;
}

if (operation === 'delete') {
  await channelRequest('DELETE', { allowMissing: true });
  appendFileSync(summary, `Removed Firebase preview channel \`${channel}\` if it existed.\n`);
} else {
  const previous = await channelRequest('GET', { allowMissing: operation === 'preview' });
  const identity = JSON.parse(readFileSync('build/web/build-info.json', 'utf8'));
  const previousRelease = previous?.release?.name ?? 'first deployment';

  writeFileSync('.firebaserc', JSON.stringify({
    targets: { [project]: { hosting: { 'cozy-home': [site] } } },
  }) + '\n');
  const args = operation === 'live' ? ['deploy', '--only', 'hosting:cozy-home'] :
    ['hosting:channel:deploy', channel, '--only', 'cozy-home', '--expires', '3d', '--no-authorized-domains'];
  execFileSync('tools/hosting/node_modules/.bin/firebase', [
    ...args, '--project', project, '--non-interactive',
  ], { stdio: 'inherit', timeout: 180_000 });

  const limit = operation === 'live' ? 2 : 1;
  const published = await channelRequest('PATCH', {
    query: '?updateMask=retainedReleaseCount',
    body: { retainedReleaseCount: limit },
  });
  assert.equal(published.retainedReleaseCount, limit);
  const url = verifyChannelUrl(published.url);
  appendFileSync(summary,
    `### Firebase Hosting\n- URL: ${url}\n- Commit: \`${identity.commit}\`\n` +
    `- PR: ${identity.pr ? '#' + identity.pr : 'main'}\n- CI run: ${identity.runId}, attempt ${identity.runAttempt}\n` +
    `- Content SHA-256: \`${identity.contentChecksum}\`\n- Previous release: \`${previousRelease}\`\n` +
    `- Published release: \`${published.release?.name ?? 'unavailable'}\`\n- Previous releases retained: ${limit}\n`);

  let verified = false;
  for (let attempt = 0; attempt < 10; attempt++) {
    try {
      const response = await fetch(`${url}/build-info.json`, { cache: 'no-store', signal: AbortSignal.timeout(5_000) });
      if (response.ok && JSON.stringify(await response.json()) === JSON.stringify(identity)) {
        verified = true;
        break;
      }
    } catch {
      // Wait for the new release to become available over HTTPS.
    }
    await delay(2_000);
  }
  assert(verified, 'Firebase published a release but HTTPS did not return the expected build identity');
  appendFileSync(output, `url=${url}\ncontent_checksum=${identity.contentChecksum}\n`);
}
