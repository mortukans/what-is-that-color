// App Store listing for What is that color? 1.0.0 (idempotent: PATCHes whatever exists).
//   node tools/asc/listing.mjs            → text, categories, age rating, review details
// URLs (support / privacy / marketing) are set only when SITE is reachable, so a dead link never goes to review.
import { asc } from './client.mjs';

const VERSION = '1.0.1';
const SITE = 'https://mortukans.github.io/whatcolor';
const LOCALE = 'en-US';

const SUBTITLE = 'Name and code any color';   // ≤ 30
const PROMO = 'Point your iPhone at anything and get its color name and exact code. Save the ones you love and turn them into palettes.';
const KEYWORDS = 'color picker,hex,rgb,palette,paint,colour,eyedropper,design,swatch,match,camera,hsl,shade,decor';
const DESCRIPTION = `Point at anything. Know its color.

What is that color? reads colors live through your iPhone camera or from any photo. Tap a detail to get its plain-English name and exact code, see the main colors in a whole scene, and keep the ones you love.

POINT AND READ
• Scene: the main colors in view, with how much of the picture each one covers
• Spot: tap any detail for its name and code, with a magnifier for precise sampling
• Freeze the frame, crop to what matters, zoom in
• Torch for dark corners; works with the front camera too

KEEP THE EXACT CODE
• HEX, RGB and HSL, each one tap to copy
• Black and white text contrast on the color, with a pass or fail for readability
• Five lighter and darker shades

PALETTES
• Save favorites, then pick and reorder them into named palettes
• Enter a HEX code or pick from your photos
• Share a clean palette card (PNG) or a list of codes. Exports never include your photo, the date or your notes
• Fill screen: show any color, or swipe through a palette, on the whole display

PRIVATE BY DESIGN
No account, no ads, no tracking. Color analysis happens on your iPhone, camera frames are never saved, and your favorites and palettes stay on your device.

Camera readings vary with light. For paint or print matching, compare against a physical sample.

Privacy Policy: ${SITE}/privacy.html`;

const WHATS_NEW = undefined; // not allowed on a first version
const REVIEW_NOTES = `What is that color? reads colors through the camera or from a photo. No account, no network, no in-app purchases.

Main flow: Welcome → Use camera (allow camera) → the Scan tab shows the live camera. Scene shows the main colors; tap the image (or Spot) to sample one point. The round button freezes the frame; Retake returns to live. The photo button (bottom left) opens the system photo picker instead.

Heart saves a color to Favorites. Favorites → Select → Create palette makes a palette. Palettes → a palette → Share exports a PNG card or HEX list. On a color or palette, "Fill screen" shows it full screen.

If camera access is denied, the app still works with photos.`;

const app = (await asc('GET', '/apps?filter[bundleId]=lv.whatcolor.app')).data[0];
const siteUp = await fetch(`${SITE}/privacy.html`).then(r => r.ok).catch(() => false);
console.log('site reachable:', siteUp);

// version: string must match the builds (VERSION)
let ver = (await asc('GET', `/apps/${app.id}/appStoreVersions?filter[platform]=IOS&limit=5`)).data.find(v => v.attributes.appStoreState === 'PREPARE_FOR_SUBMISSION');
if (ver.attributes.versionString !== VERSION) {
  ver = (await asc('PATCH', `/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id, attributes: { versionString: VERSION } } })).data;
  console.log('version renamed to', VERSION);
}
await asc('PATCH', `/appStoreVersions/${ver.id}`, { data: { type: 'appStoreVersions', id: ver.id,
  attributes: { copyright: '2026 Mārtiņš Mortukāns', releaseType: 'AFTER_APPROVAL' } } });

// version text
const vl = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreVersionLocalizations`)).data.find(l => l.attributes.locale === LOCALE);
const vAttrs = { description: DESCRIPTION, keywords: KEYWORDS, promotionalText: PROMO };
if (siteUp) { vAttrs.supportUrl = `${SITE}/`; vAttrs.marketingUrl = `${SITE}/`; }
await asc('PATCH', `/appStoreVersionLocalizations/${vl.id}`, { data: { type: 'appStoreVersionLocalizations', id: vl.id, attributes: vAttrs } });
console.log('version text set', KEYWORDS.length, 'keyword chars,', DESCRIPTION.length, 'description chars');

// app info: subtitle, privacy URL, categories
const info = (await asc('GET', `/apps/${app.id}/appInfos`)).data.find(i => (i.attributes.appStoreState ?? i.attributes.state) !== 'READY_FOR_DISTRIBUTION');
const il = (await asc('GET', `/appInfos/${info.id}/appInfoLocalizations`)).data.find(l => l.attributes.locale === LOCALE);
const iAttrs = { subtitle: SUBTITLE };
if (siteUp) iAttrs.privacyPolicyUrl = `${SITE}/privacy.html`;
await asc('PATCH', `/appInfoLocalizations/${il.id}`, { data: { type: 'appInfoLocalizations', id: il.id, attributes: iAttrs } });
await asc('PATCH', `/appInfos/${info.id}`, { data: { type: 'appInfos', id: info.id, relationships: {
  primaryCategory: { data: { type: 'appCategories', id: 'GRAPHICS_AND_DESIGN' } },
  secondaryCategory: { data: { type: 'appCategories', id: 'UTILITIES' } } } } });
console.log('subtitle + categories set (Graphics & Design; secondary Utilities)');

// age rating: a colour utility with no objectionable content → 4+. Apple mixes string levels and booleans; the field set
// changes over time, so answer every field the declaration has ("NONE" / false by type).
{
  const decl = (await asc('GET', `/appInfos/${info.id}/ageRatingDeclaration`)).data;
  const skip = ['kidsAgeBand', 'ageRatingOverride', 'ageRatingOverrideV2', 'koreaAgeRatingOverride', 'developerAgeRatingInfoUrl', 'gracRatingClassificationNumber'];
  const attrs = Object.fromEntries(Object.keys(decl.attributes).filter(k => !skip.includes(k)).map(k => [k, 'NONE']));
  for (let t = 0; t < 40; t++) {
    try { await asc('PATCH', `/ageRatingDeclarations/${decl.id}`, { data: { type: 'ageRatingDeclarations', id: decl.id, attributes: attrs } }); console.log('age rating answered (4+)'); break; }
    catch (e) {
      const bools = [...e.message.matchAll(/attribute '(\w+)'\. Expected a BOOLEAN/g)].map(m => m[1]);
      if (!bools.length) { console.log('age rating:', e.message.slice(0, 300)); break; }
      for (const k of bools) attrs[k] = false;   // no ads, no user content, no location sharing
    }
  }
}

// content rights: no third-party content (own art; sample photo is an original render from the design package)
try { await asc('PATCH', `/apps/${app.id}`, { data: { type: 'apps', id: app.id, attributes: { contentRightsDeclaration: 'DOES_NOT_USE_THIRD_PARTY_CONTENT' } } }); console.log('content rights set'); }
catch (e) { console.log('content rights:', e.message.slice(0, 200)); }

// review details: contact copied from the owner's other app, notes, no demo account (no accounts)
const uz = (await asc('GET', '/apps/6816056345/appStoreVersions?limit=1')).data[0];
const contact = (await asc('GET', `/appStoreVersions/${uz.id}/appStoreReviewDetail`)).data.attributes;
const rAttrs = { contactFirstName: contact.contactFirstName, contactLastName: contact.contactLastName, contactPhone: contact.contactPhone,
  contactEmail: contact.contactEmail, demoAccountRequired: false, notes: REVIEW_NOTES };
let rd = null;
try { rd = (await asc('GET', `/appStoreVersions/${ver.id}/appStoreReviewDetail`)).data; } catch { /* none yet */ }
if (rd) await asc('PATCH', `/appStoreReviewDetails/${rd.id}`, { data: { type: 'appStoreReviewDetails', id: rd.id, attributes: rAttrs } });
else await asc('POST', '/appStoreReviewDetails', { data: { type: 'appStoreReviewDetails', attributes: rAttrs, relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: ver.id } } } } });
console.log('review details + notes set');
