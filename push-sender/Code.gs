/**
 * مُرسل إشعارات الموبايل لتطبيق شمامسة مارجرجس الظاهر.
 * كل دقيقة بيشوف الإشعارات الجديدة في Firestore (notes) ويبعتها على OneSignal.
 * الإعدادات في Script Properties: ONESIGNAL_APP_ID و ONESIGNAL_KEY
 * أول مرة: شغّل setup() مرة واحدة.
 */
var PROJECT = 'shamamsa-zaher';
var FS = 'https://firestore.googleapis.com/v1/projects/' + PROJECT + '/databases/(default)/documents';

function setup() {
  ScriptApp.getProjectTriggers().forEach(function (t) { ScriptApp.deleteTrigger(t); });
  ScriptApp.newTrigger('tick').timeBased().everyMinutes(1).create();
  // نبدأ من دلوقتي، علشان الإشعارات القديمة متتبعتش
  PropertiesService.getScriptProperties().setProperty('LAST_AT', new Date().toISOString());
  Logger.log('ready');
}

function fsQuery(q) {
  var r = UrlFetchApp.fetch(FS + ':runQuery', {
    method: 'post', contentType: 'application/json', muteHttpExceptions: true,
    headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() },
    payload: JSON.stringify({ structuredQuery: q })
  });
  if (r.getResponseCode() !== 200) throw new Error('Firestore ' + r.getResponseCode() + ' ' + r.getContentText());
  return JSON.parse(r.getContentText()).filter(function (x) { return x.document; }).map(function (x) { return x.document; });
}
function val(f) {
  if (!f) return null;
  if ('stringValue' in f) return f.stringValue;
  if ('timestampValue' in f) return f.timestampValue;
  if ('nullValue' in f) return null;
  return null;
}

function tick() {
  var lock = LockService.getScriptLock();
  if (!lock.tryLock(5000)) return;
  try {
    var props = PropertiesService.getScriptProperties();
    var last = props.getProperty('LAST_AT') || new Date().toISOString();
    var docs = fsQuery({
      from: [{ collectionId: 'notes' }],
      where: { fieldFilter: { field: { fieldPath: 'at' }, op: 'GREATER_THAN', value: { timestampValue: last } } },
      orderBy: [{ field: { fieldPath: 'at' }, direction: 'ASCENDING' }],
      limit: 30
    });
    docs.forEach(function (d) {
      var f = d.fields || {};
      try { sendNote(val(f.to), val(f.title) || '', val(f.body) || ''); } catch (e) { Logger.log(e); }
      last = val(f.at) || last;
    });
    props.setProperty('LAST_AT', last);
  } finally { lock.releaseLock(); }
}

/** to: فاضي = الكل، 'admin' = المسئولين، غير كده = شماس واحد (ومعاه صاحب الموبايل لو حساب عائلي) */
function sendNote(to, title, body) {
  var target;
  if (!to) {
    target = { included_segments: ['Total Subscriptions'] };
  } else if (to === 'admin') {
    var ids = fsQuery({ from: [{ collectionId: 'users' }], where: { fieldFilter: { field: { fieldPath: 'role' }, op: 'EQUAL', value: { stringValue: 'admin' } } } })
      .map(function (d) { return d.name.split('/').pop(); });
    if (!ids.length) return;
    target = { include_aliases: { external_id: ids }, target_channel: 'push' };
  } else {
    var ids2 = [to];
    var r = UrlFetchApp.fetch(FS + '/users/' + encodeURIComponent(to), { muteHttpExceptions: true, headers: { Authorization: 'Bearer ' + ScriptApp.getOAuthToken() } });
    if (r.getResponseCode() === 200) {
      var fam = val((JSON.parse(r.getContentText()).fields || {}).familyOf);
      if (fam) ids2.push(fam);
    }
    target = { include_aliases: { external_id: ids2 }, target_channel: 'push' };
  }
  push(target, title, body);
}

function push(target, title, body) {
  var p = PropertiesService.getScriptProperties();
  var payload = { app_id: p.getProperty('ONESIGNAL_APP_ID'), headings: { en: title, ar: title }, contents: { en: body || title, ar: body || title } };
  for (var k in target) payload[k] = target[k];
  var r = UrlFetchApp.fetch('https://api.onesignal.com/notifications?c=push', {
    method: 'post', contentType: 'application/json', muteHttpExceptions: true,
    headers: { Authorization: 'Key ' + p.getProperty('ONESIGNAL_KEY') },
    payload: JSON.stringify(payload)
  });
  Logger.log(r.getResponseCode() + ' ' + r.getContentText());
}

/** تجربة: يبعت إشعار للكل */
function testPush() { push({ included_segments: ['Total Subscriptions'] }, 'تجربة الإشعارات', 'لو وصلك ده يبقى الإشعارات شغالة ✅'); }
