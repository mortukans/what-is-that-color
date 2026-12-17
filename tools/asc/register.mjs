// Registers the bundle id (idempotent). The app record itself must be created in App Store Connect's web UI.
import { asc, BUNDLE_ID } from './client.mjs';
const found = await asc('GET', `/bundleIds?filter[identifier]=${BUNDLE_ID}`);
const hit = found.data.find((b) => b.attributes.identifier === BUNDLE_ID);
if (hit) console.log('already registered', hit.id);
else {
  const r = await asc('POST', '/bundleIds', { data: { type: 'bundleIds', attributes: { identifier: BUNDLE_ID, name: 'What Color', platform: 'IOS' } } });
  console.log('registered', r.data.id);
}
const apps = await asc('GET', `/apps?filter[bundleId]=${BUNDLE_ID}`);
console.log('app records:', apps.data.map((a) => `${a.id} ${a.attributes.name}`));
