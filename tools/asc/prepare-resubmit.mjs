// Attach a build and the App Review video to the editable version (does not submit).
//   node tools/asc/prepare-resubmit.mjs <buildNumber> <video.mp4>
import { readFileSync } from 'node:fs';
import { basename } from 'node:path';
import { createHash } from 'node:crypto';
import { asc } from './client.mjs';
const APP = '6848824920', [buildNo, file] = process.argv.slice(2);
const v = (await asc('GET', `/apps/${APP}/appStoreVersions?limit=5`)).data.find(x => x.attributes.versionString === '1.0.1');
const build = (await asc('GET', `/apps/${APP}/builds?limit=30`)).data.find(x => x.attributes.version === buildNo);
if (build?.attributes.processingState !== 'VALID') throw new Error('build not VALID');
await asc('PATCH', `/appStoreVersions/${v.id}/relationships/build`, { data: { type: 'builds', id: build.id } });
console.log('build now:', (await asc('GET', `/appStoreVersions/${v.id}/build`)).data.attributes.version);
const rd = (await asc('GET', `/appStoreVersions/${v.id}/appStoreReviewDetail`)).data;
const have = (await asc('GET', `/appStoreReviewDetails/${rd.id}/appStoreReviewAttachments`)).data;
if (have.some(a => a.attributes.fileName === basename(file))) { console.log('video already attached'); process.exit(0); }
const buf = readFileSync(file);
const a = (await asc('POST', '/appStoreReviewAttachments', { data: { type: 'appStoreReviewAttachments', attributes: { fileName: basename(file), fileSize: buf.length },
  relationships: { appStoreReviewDetail: { data: { type: 'appStoreReviewDetails', id: rd.id } } } } })).data;
for (const o of a.attributes.uploadOperations) {
  const r = await fetch(o.url, { method: o.method, headers: Object.fromEntries(o.requestHeaders.map(h => [h.name, h.value])), body: buf.subarray(o.offset, o.offset + o.length) });
  if (!r.ok) throw new Error('upload ' + r.status);
}
await asc('PATCH', `/appStoreReviewAttachments/${a.id}`, { data: { type: 'appStoreReviewAttachments', id: a.id, attributes: { uploaded: true, sourceFileChecksum: createHash('md5').update(buf).digest('hex') } } });
await new Promise(r => setTimeout(r, 8000));
console.log('attachment', JSON.stringify((await asc('GET', `/appStoreReviewAttachments/${a.id}`)).data.attributes.assetDeliveryState));
