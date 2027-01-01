/* Sidebar weather card. Runs on all APPLE pages, above the version block. */
(() => {
 'use strict';
 const host = document.getElementById('m-sidebar-weather');
 if (!host) return;
 const base = (document.body.dataset.home || '').replace(/\/$/, '');
 if (!base) return;
 const REFRESH = 30 * 60 * 1000;
 const RETRY = 5 * 60 * 1000;
 let data = null, error = null, busy = false, timer = null, clockTimer = null, needsCity = false, pendingRefresh = false, cityPicker = null;

 const node = (tag, cls, text) => {
  const element = document.createElement(tag);
  if (cls) element.className = cls;
  if (text != null) element.textContent = text;
  return element;
 };
 const num = (value, suffix) => value == null || !Number.isFinite(Number(value)) ? '--' : Math.round(Number(value)) + suffix;
 const pad = value => String(value).padStart(2, '0');
 const lunarDay = day => {
  if (day <= 10) return '初' + ['', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'][day];
  if (day < 20) return '十' + ['', '一', '二', '三', '四', '五', '六', '七', '八', '九'][day - 10];
  if (day === 20) return '二十';
  if (day < 30) return '廿' + ['', '一', '二', '三', '四', '五', '六', '七', '八', '九'][day - 20];
  return '三十';
 };
 const lunarDate = date => {
  try {
   const raw = new Intl.DateTimeFormat('zh-CN-u-ca-chinese', { month: 'long', day: 'numeric' }).format(date);
   const match = raw.match(/^(.*?)(\d+)日?$/);
   return match ? '农历' + match[1] + lunarDay(Number(match[2])) : '农历' + raw;
  } catch (_) {
   return '农历--';
  }
 };
 const clock = node('div', 'm-sidebar-clock');
 const renderClock = () => {
  const now = new Date();
  const weekday = new Intl.DateTimeFormat('zh-CN', { weekday: 'long' }).format(now);
  clock.replaceChildren(
   node('div', 'm-sidebar-clock-time', pad(now.getHours()) + ':' + pad(now.getMinutes()) + ':' + pad(now.getSeconds())),
   node('div', 'm-sidebar-clock-date', now.getFullYear() + '年' + pad(now.getMonth() + 1) + '月' + pad(now.getDate()) + '日'),
   node('div', 'm-sidebar-clock-meta', weekday + ' · ' + lunarDate(now)));
 };

 const csrfToken = () => (window.L && window.L.env && window.L.env.token) || '';
 const cityLabel = item => {
  const values = [item && (item.province || item.region), item && item.city, item && item.district];
  const seen = new Set();
  return values.filter(value => {
   if (!value || seen.has(value)) return false;
   seen.add(value);
   return true;
  }).join(' · ');
 };

 const createCityPicker = () => {
  const dialog = node('dialog', 'm-client-dialog m-weather-dialog');
  dialog.setAttribute('aria-labelledby', 'm-weather-city-title');
  const heading = node('div', 'm-background-heading');
  const title = node('h2', '', '选择天气城市');
  title.id = 'm-weather-city-title';
  const close = node('button', 'm-weather-dialog-close', '关闭');
  close.type = 'button';
  close.addEventListener('click', () => dialog.close());
  heading.append(title, close);
  const hint = node('p', 'm-weather-dialog-hint', '输入城市或区县名称，从省 / 市 / 区县结果中选择。');
  const form = node('form', 'm-weather-search-form');
  const input = node('input', 'm-weather-search-input');
  input.type = 'search';
  input.placeholder = '城市或区县，如：珠海、香洲';
  input.autocomplete = 'off';
  input.maxLength = 64;
  input.setAttribute('aria-label', '城市名称');
  const search = node('button', 'm-weather-search-button', '搜索');
  search.type = 'submit';
  form.append(input, search);
  const status = node('div', 'm-weather-search-status');
  status.setAttribute('role', 'status');
  const results = node('div', 'm-weather-results');
  dialog.append(heading, hint, form, status, results);

  const doSearch = async () => {
   const q = input.value.trim();
   if (!q) { status.textContent = '请输入城市或区县名'; results.replaceChildren(); return; }
   if (search.disabled) return;
   search.disabled = true;
   status.textContent = '正在搜索…';
   results.replaceChildren();
   try {
    const response = await fetch(base + '/weather_search?q=' + encodeURIComponent(q), { cache: 'no-store', headers: { Accept: 'application/json' } });
    const payload = await response.json().catch(() => ({}));
    if (!response.ok || payload.error) throw new Error(payload.error || ('HTTP ' + response.status));
    const list = Array.isArray(payload && payload.results) ? payload.results : [];
    if (!list.length) { status.textContent = '未找到匹配的城市或区县，请换个关键词'; return; }
    const total = Number(payload.total) || list.length;
    status.textContent = total > list.length
      ? '匹配 ' + total + ' 个，显示前 ' + list.length + ' 个，请输入更具体的城市或区县'
      : '找到 ' + total + ' 个结果';
    list.forEach(item => {
     const result = node('button', 'm-weather-result');
     result.type = 'button';
     result.textContent = item.label || [item.province || item.region, item.city || item.name, item.district].filter(Boolean).join(' · ');
     result.addEventListener('click', async () => {
      results.querySelectorAll('button').forEach(button => button.disabled = true);
      status.textContent = '正在保存…';
      try {
       const params = new URLSearchParams();
       params.set('token', csrfToken());
       params.set('province', item.province || item.region || '');
       params.set('city', item.city || item.name || '');
       params.set('district', item.district || item.name || '');
       params.set('country', item.country || '中国');
       params.set('adcode', item.adcode || '');
       params.set('latitude', String(item.latitude));
       params.set('longitude', String(item.longitude));
       const saved = await fetch(base + '/weather_city', {
        method: 'POST',
        headers: { 'Content-Type': 'application/x-www-form-urlencoded', Accept: 'application/json' },
        body: params.toString()
       });
       const resultData = await saved.json().catch(() => ({}));
       if (!saved.ok || !resultData.ok) throw new Error(resultData.error || '保存城市失败');
       dialog.close();
       data = null; error = null; needsCity = false;
       load(true);
      } catch (failure) {
       status.textContent = failure.message || '保存失败';
       results.querySelectorAll('button').forEach(button => button.disabled = false);
      }
     });
     results.append(result);
    });
   } catch (failure) {
    status.textContent = '搜索失败：' + (failure.message || '网络错误');
   } finally {
    search.disabled = false;
   }
  };
  form.addEventListener('submit', event => { event.preventDefault(); doSearch(); });
  dialog.addEventListener('click', event => { if (event.target === dialog) dialog.close(); });
  document.body.append(dialog);
  return { dialog, input, status, results };
 };

 const openCityPicker = () => {
  if (!cityPicker) cityPicker = createCityPicker();
  cityPicker.status.textContent = '';
  cityPicker.results.replaceChildren();
  if (typeof cityPicker.dialog.showModal === 'function') {
   if (!cityPicker.dialog.open) cityPicker.dialog.showModal();
  } else {
   cityPicker.dialog.setAttribute('open', '');
  }
  setTimeout(() => cityPicker.input && cityPicker.input.focus(), 0);
 };

 const render = () => {
  renderClock();
  host.replaceChildren();
  const card = node('section', 'm-sidebar-weather-card');
  if (!needsCity) card.title = '点击刷新天气';
  const head = node('div', 'm-sidebar-weather-head');
  head.append(node('span', 'm-sidebar-weather-title', '天气'));
  if (!needsCity) {
   const button = node('button', 'm-weather-refresh', '刷新');
   button.type = 'button';
   button.setAttribute('aria-label', '刷新天气');
   button.addEventListener('click', event => { event.stopPropagation(); load(true); });
   head.append(button);
  }
  card.append(head);
  if (needsCity) {
   card.append(node('div', 'm-sidebar-weather-empty', '未选择城市'));
   const select = node('button', 'm-weather-city-select', '选择城市');
   select.type = 'button';
   select.setAttribute('aria-label', '选择天气城市');
   select.addEventListener('click', event => { event.stopPropagation(); openCityPicker(); });
   card.append(select);
  } else if (!data) {
   card.append(node('div', 'm-sidebar-weather-empty', error ? '天气暂不可用，5 分钟后重试' : '正在获取天气…'));
  } else {
   const main = node('div', 'm-sidebar-weather-main');
   main.append(node('strong', '', num(data.temperature, '°')), node('span', 'm-sidebar-weather-condition', data.weather || '天气未知'));
   const city = node('button', 'm-sidebar-weather-city m-weather-city');
   city.type = 'button';
   city.title = '更换天气城市';
   city.append(document.createTextNode(cityLabel(data) || '未知地区'));
   city.append(node('span', 'm-weather-city-change', '更换'));
   city.addEventListener('click', event => { event.stopPropagation(); openCityPicker(); });
   const when = data.updated ? new Date(data.updated * 1000).toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' }) : '--:--';
   card.append(main, city,
    node('div', 'm-sidebar-weather-meta', '湿度 ' + num(data.humidity, '%') + ' · 高 ' + num(data.high, '°') + ' / 低 ' + num(data.low, '°')),
    node('small', 'm-sidebar-weather-updated', '更新 ' + when + (error ? ' · 重试中' : '')));
  }
  if (!needsCity) card.addEventListener('click', () => load(true));
  host.replaceChildren(clock, card);
 };

 const schedule = delay => {
  clearTimeout(timer);
  timer = setTimeout(() => load(false), delay);
 };

 const load = manual => {
  if (busy) {
   if (manual) pendingRefresh = true;
   return;
  }
  busy = true;
  clearTimeout(timer);
  fetch(base + '/weather' + (manual ? '?refresh=1' : ''), { cache: 'no-store', headers: { Accept: 'application/json' } })
   .then(response => {
    if (!response.ok) throw new Error('HTTP ' + response.status);
    return response.json();
   }).then(payload => {
    if (payload && payload.needs_city) {
     needsCity = true;
     data = null;
     error = payload.error || '请选择天气城市';
    } else if (payload && payload.error) {
     needsCity = false;
     error = payload.error;
     if (payload.city || payload.temperature != null) data = payload;
    } else {
     needsCity = false;
     data = payload || null;
     error = null;
    }
   }).catch(failure => {
    needsCity = false;
    error = failure.message || '获取失败';
   }).finally(() => {
    busy = false;
    render();
    if (pendingRefresh) {
     pendingRefresh = false;
     load(true);
     return;
    }
    if (!needsCity) schedule(error ? RETRY : REFRESH);
   });
 };

 window.addEventListener('pagehide', () => {
  clearTimeout(timer);
  clearInterval(clockTimer);
 }, { once: true });
 renderClock();
 render();
 load(false);
 clockTimer = setInterval(renderClock, 1000);
})();
