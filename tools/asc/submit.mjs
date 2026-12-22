// Attach a build to the VERSION below and submit it for App Review.
//   node tools/asc/submit.mjs <buildNumber>
import { asc } from './client.mjs';
const APP_ID = '6848824920';
const VERSION = '1.0.1';
const buildNo = process.argv[2];
if (!buildNo) throw new Error('usage: submit.mjs <buildNumber>');

const vers = await asc('GET', `/apps/${APP_ID}/appStoreVersions?filter[platform]=IOS&limit=5`);
const v = vers.data.find(x => x.attributes.versionString === VERSION);
console.log('version', v.id, v.attributes.appStoreState);

const b = await asc('GET', `/apps/${APP_ID}/builds?limit=30`);
const build = b.data.find(x => x.attributes.version === buildNo);
if (build?.attributes.processingState !== 'VALID') throw new Error(`build ${buildNo}: ${build?.attributes.processingState}`);
await asc('PATCH', `/appStoreVersions/${v.id}/relationships/build`, { data: { type: 'builds', id: build.id } });
console.log('attached build', buildNo);

// Reuse a draft submission (e.g. left by an earlier failed attempt); stop if one is already with Apple.
const open = await asc('GET', `/reviewSubmissions?filter[app]=${APP_ID}&filter[state]=READY_FOR_REVIEW,WAITING_FOR_REVIEW,IN_REVIEW&limit=5`);
if (open.data.some(s => s.attributes.state !== 'READY_FOR_REVIEW')) { console.log('already submitted', open.data.map(s => s.id + ' ' + s.attributes.state)); process.exit(0); }
const subId = open.data[0]?.id ?? (await asc('POST', '/reviewSubmissions', { data: { type: 'reviewSubmissions', attributes: { platform: 'IOS' },
  relationships: { app: { data: { type: 'apps', id: APP_ID } } } } })).data.id;
const items = await asc('GET', `/reviewSubmissions/${subId}/items`);
if (!items.data.length) {
  await asc('POST', '/reviewSubmissionItems', { data: { type: 'reviewSubmissionItems', relationships: {
    reviewSubmission: { data: { type: 'reviewSubmissions', id: subId } },
    appStoreVersion: { data: { type: 'appStoreVersions', id: v.id } } } } });
}
const done = await asc('PATCH', `/reviewSubmissions/${subId}`, { data: { type: 'reviewSubmissions', id: subId, attributes: { submitted: true } } });
console.log('submitted', done.data.attributes.state);
