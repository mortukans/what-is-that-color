// Puts review/apple-2.1-reply.txt (minus greeting/sign-off) into the App Review notes of the editable version.
import { readFileSync } from 'node:fs';
import { asc } from './client.mjs';
const txt = readFileSync(new URL('../../review/apple-2.1-reply.txt', import.meta.url), 'utf8')
  .replace(/^Hello[^\n]*\n\n/, '').replace(/\n\nThank you\.\s*$/, '')
  .replace('Attached: a screen recording', 'A screen recording (attached here, in App Review Information: WhatColor-iPhone-recording.mp4)');
const vers = (await asc('GET', '/apps/6848824920/appStoreVersions?filter[platform]=IOS&limit=5')).data;
const ver = vers.find(v => ['REJECTED', 'PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED'].includes(v.attributes.appStoreState));
console.log('version', ver.attributes.versionString, ver.attributes.appStoreState, txt.length, 'chars');
const rd = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data;
await asc('PATCH', `/appStoreReviewDetails/${rd.id}`, { data: { type: 'appStoreReviewDetails', id: rd.id, attributes: { notes: txt } } });
console.log('notes updated');
