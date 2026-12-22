// Mark the rejected item of the open submission as resolved and send the same submission back to App Review.
import { asc } from './client.mjs';
const APP = '6848824920';
const sub = (await asc('GET', `/apps/${APP}/reviewSubmissions?limit=5`)).data.find(s => s.attributes.state === 'UNRESOLVED_ISSUES');
if (!sub) throw new Error('no submission with unresolved issues');
for (const i of (await asc('GET', `/reviewSubmissions/${sub.id}/items`)).data) if (i.attributes.state === 'REJECTED')
  await asc('PATCH', `/reviewSubmissionItems/${i.id}`, { data: { type: 'reviewSubmissionItems', id: i.id, attributes: { resolved: true } } });
await asc('PATCH', `/reviewSubmissions/${sub.id}`, { data: { type: 'reviewSubmissions', id: sub.id, attributes: { submitted: true } } });
