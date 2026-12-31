/* Sidebar weather card. Runs on all MYOS pages, above the version block. */
(() => {
 'use strict';
 const host = document.getElementById('m-sidebar-weather');
 if (!host) return;
 const base = (document.body.dataset.home || '').replace(/\/$/, '');
 if (!base) return;
 const REFRESH = 30 * 60 * 1000;
 const RETRY = 5 * 60 * 1000;
 let data = null, error = null, busy = false, timer = null, clockTimer = null, needCity = false, cityDialog = null;

 const node = (tag, cls, text) => {
  const element = document.createElement(tag);
  if (cls) element.className = cls;
  if (text != null) element.textContent = text;
  return element;
 };
 const num = (value, suffix) => value == null || !Number.isFinite(Number(value)) ? '--' : Math.round(Number(value)) + suffix;
 const pad = value => String(value).padStart(2, '0');
 const placeLabel = value => [...new Set([value?.admin1, value?.admin2, value?.admin3, value?.city || value?.name, value?.country].filter(Boolean))].join(' · ');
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

 const saveCity = async (place, status) => {
  status.textContent = '正在保存…';
  const body = new URLSearchParams({
   token: (window.L && window.L.env && window.L.env.token) || '',
   city: place.name || place.city || '',
   admin1: place.admin1 || '',
   admin2: place.admin2 || '',
   admin3: place.admin3 || '',
   country: place.country || '',
   latitude: String(place.latitude),
   longitude: String(place.longitude)
  });
  const response = await fetch(base + '/weather_city', {
   method: 'POST',
   headers: { 'Content-Type': 'application/x-www-form-urlencoded', Accept: 'application/json' },
   body: body.toString()
  });
  const result = await response.json().catch(() => ({}));
  if (!response.ok || !result.city) throw new Error(result.error || '保存城市失败');
  needCity = false; data = null; error = null;
  if (cityDialog) cityDialog.close();
  render();
  load(true);
 };

 const openCityDialog = () => {
  if (cityDialog) { cityDialog.close(); return; }
  const dialog = node('dialog', 'm-client-dialog m-weather-city-dialog');
  cityDialog = dialog;
  dialog.setAttribute('aria-labelledby', 'm-weather-city-title');
  const title = node('h2', '', '选择天气城市');
  title.id = 'm-weather-city-title';
  const hint = node('p', '', '输入城市名（如“北京”或“珠海市”），会列出其全部区/县供选择；也可直接输入区县名（如“香洲区”）。天气只使用你选的地点，不再自动定位。');
  const form = node('form', 'm-weather-city-form');
  const input = node('input', 'm-weather-city-input');
  input.type = 'search'; input.placeholder = '输入城市或区县名，如：北京、珠海市'; input.autocomplete = 'off';
  input.setAttribute('aria-label', '城市名');
  const search = node('button', 'm-pill-button', '搜索'); search.type = 'submit';
  form.append(input, search);
  const status = node('p', 'm-weather-city-status', ''); status.setAttribute('role', 'status');
  const list = node('div', 'm-weather-city-results');
  const close = node('button', 'm-pill-button', '关闭'); close.type = 'button'; close.addEventListener('click', () => dialog.close());
  dialog.append(title, hint, form, status, list, close);
  document.body.append(dialog);
  dialog.addEventListener('close', () => { if (cityDialog === dialog) cityDialog = null; dialog.remove(); });
  let searchSeq = 0;
  form.addEventListener('submit', async event => {
   event.preventDefault();
   const query = input.value.trim();
   if (!query) { status.textContent = '请输入城市名'; input.focus(); return; }
   const seq = ++searchSeq;
   search.disabled = true;
   status.textContent = '正在搜索…';
   list.replaceChildren();
   try {
    const response = await fetch(base + '/weather_city_search?q=' + encodeURIComponent(query), { cache: 'no-store', headers: { Accept: 'application/json' } });
    const result = await response.json().catch(() => ({}));
    if (seq !== searchSeq) return;
    if (!response.ok || result.error) throw new Error(result.error || '城市搜索失败');
    const results = Array.isArray(result.results) ? result.results : [];
    if (!results.length) { status.textContent = '未找到匹配城市，换个关键词试试'; return; }
    status.textContent = '请选择具体地点：';
    list.replaceChildren(...results.map(place => {
     const option = node('button', 'm-weather-city-result', placeLabel(place));
     option.type = 'button';
     option.addEventListener('click', async () => {
      list.querySelectorAll('button').forEach(button => button.disabled = true);
      try {
       await saveCity(place, status);
      } catch (failure) {
       status.textContent = failure.message || '保存城市失败';
       list.querySelectorAll('button').forEach(button => button.disabled = false);
      }
     });
     return option;
    }));
   } catch (failure) {
    if (seq === searchSeq) status.textContent = failure.message || '城市搜索失败';
   } finally {
    search.disabled = false;
   }
  });
  dialog.showModal();
  input.focus();
 };

 const render = () => {
  renderClock();
  host.replaceChildren();
  const card = node('section', 'm-sidebar-weather-card');
  card.title = '点击刷新天气';
  const head = node('div', 'm-sidebar-weather-head');
  head.append(node('span', 'm-sidebar-weather-title', '天气'));
  const actions = node('div', 'm-weather-actions');
  const cityButton = node('button', 'm-weather-refresh', '选择城市');
  cityButton.type = 'button';
  cityButton.setAttribute('aria-label', '手动选择天气城市');
  cityButton.addEventListener('click', event => { event.stopPropagation(); openCityDialog(); });
  const button = node('button', 'm-weather-refresh', '刷新');
  button.type = 'button';
  button.setAttribute('aria-label', '刷新天气');
  button.addEventListener('click', event => { event.stopPropagation(); load(true); });
  actions.append(cityButton, button);
  head.append(actions);
  card.append(head);
  if (!data) {
   if (needCity) {
    card.append(node('div', 'm-sidebar-weather-empty', '请选择城市查看天气'));
    const pick = node('button', 'm-pill-button m-weather-pick', '选择城市');
    pick.type = 'button';
    pick.addEventListener('click', event => { event.stopPropagation(); openCityDialog(); });
    card.append(pick);
   } else {
    card.append(node('div', 'm-sidebar-weather-empty', error ? '天气暂不可用，5 分钟后重试' : '正在获取天气…'));
   }
  } else {
   const main = node('div', 'm-sidebar-weather-main');
   main.append(node('strong', '', num(data.temperature, '°')), node('span', 'm-sidebar-weather-condition', data.weather || '天气未知'));
   const when = data.updated ? new Date(data.updated * 1000).toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' }) : '--:--';
   card.append(main,
    node('div', 'm-sidebar-weather-city', placeLabel(data) || '未知地区'),
    node('div', 'm-sidebar-weather-meta', '湿度 ' + num(data.humidity, '%') + ' · 高 ' + num(data.high, '°') + ' / 低 ' + num(data.low, '°')),
    node('small', 'm-sidebar-weather-updated', '更新 ' + when + (error ? ' · 重试中' : '')));
  }
  card.addEventListener('click', () => load(true));
  host.replaceChildren(clock, card);
 };

 const schedule = delay => {
  clearTimeout(timer);
  timer = setTimeout(() => load(false), delay);
 };

 const load = manual => {
  if (busy) return;
  busy = true;
  clearTimeout(timer);
  fetch(base + '/weather' + (manual ? '?refresh=1' : ''), { cache: 'no-store', headers: { Accept: 'application/json' } })
   .then(response => {
    if (!response.ok) throw new Error('HTTP ' + response.status);
    return response.json();
   }).then(payload => {
    if (payload && payload.need_city) {
     needCity = true; data = null; error = null;
    } else if (payload && payload.error) {
     error = payload.error;
     if (payload.city || payload.temperature != null) data = payload;
    } else {
     data = payload || null;
     error = null;
     needCity = false;
    }
   }).catch(failure => {
    error = failure.message || '获取失败';
   }).finally(() => {
    busy = false;
    render();
    if (needCity) clearTimeout(timer); else schedule(error ? RETRY : REFRESH);
   });
 };

 window.addEventListener('pagehide', () => {
  clearTimeout(timer);
  clearInterval(clockTimer);
  if (cityDialog) cityDialog.close();
 }, { once: true });
 renderClock();
 render();
 load(false);
 clockTimer = setInterval(renderClock, 1000);
})();
