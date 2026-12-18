// Set the app Free and available in every territory except China mainland (needs a security assessment + AIGC filing).
import { asc } from './client.mjs';
const APP = '6848824920';
const pp = await asc('GET', `/apps/${APP}/appPricePoints?filter[territory]=USA&limit=1`);
const free = pp.data[0]; if (free.attributes.customerPrice !== '0.0') throw new Error('not free point');
try { await asc('POST', '/appPriceSchedules', {
  data: { type: 'appPriceSchedules', relationships: {
    app: { data: { type: 'apps', id: APP } },
    baseTerritory: { data: { type: 'territories', id: 'USA' } },
    manualPrices: { data: [{ type: 'appPrices', id: '${p0}' }] } } },
  included: [{ type: 'appPrices', id: '${p0}', attributes: { startDate: null },
    relationships: { appPricePoint: { data: { type: 'appPricePoints', id: free.id } } } }] });
console.log('price: Free'); } catch (e) { console.log('price schedule:', String(e.message).slice(0, 160)); }
let terr = [], next = '/territories?limit=200';
while (next) { const r = await asc('GET', next); terr.push(...r.data.map(t => t.id)); next = r.links?.next?.replace('https://api.appstoreconnect.apple.com/v1', ''); }
const r = await asc('POST', '/v2/appAvailabilities', {
  data: { type: 'appAvailabilities', attributes: { availableInNewTerritories: true },
    relationships: { app: { data: { type: 'apps', id: APP } },
      territoryAvailabilities: { data: terr.map((t, i) => ({ type: 'territoryAvailabilities', id: '${t' + i + '}' })) } } },
  included: terr.map((t, i) => ({ type: 'territoryAvailabilities', id: '${t' + i + '}', attributes: { available: t !== 'CHN' },
    relationships: { territory: { data: { type: 'territories', id: t } } } })) });
console.log('available in', terr.length, 'territories', r.data.id);
