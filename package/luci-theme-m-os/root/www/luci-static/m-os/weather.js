/* Sidebar weather card. Runs on all MYOS pages, above the version block. */
(() => {
 'use strict';
 const host = document.getElementById('m-sidebar-weather');
 if (!host) return;
 const base = (document.body.dataset.home || '').replace(/\/$/, '');
 if (!base) return;
 const REFRESH = 30 * 60 * 1000;
 const RETRY = 5 * 60 * 1000;
 let data = null, error = null, busy = false, timer = null, clockTimer = null;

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

 const render = () => {
  renderClock();
  host.replaceChildren();
  const card = node('section', 'm-sidebar-weather-card');
  card.title = '点击刷新天气';
  const head = node('div', 'm-sidebar-weather-head');
  head.append(node('span', 'm-sidebar-weather-title', '天气'));
  const button = node('button', 'm-weather-refresh', '刷新');
  button.type = 'button';
  button.setAttribute('aria-label', '刷新天气');
  button.addEventListener('click', event => { event.stopPropagation(); load(true); });
  head.append(button);
  card.append(head);
  if (!data) {
   card.append(node('div', 'm-sidebar-weather-empty', error ? '天气暂不可用，5 分钟后重试' : '正在获取天气…'));
  } else {
   const main = node('div', 'm-sidebar-weather-main');
   main.append(node('strong', '', num(data.temperature, '°')), node('span', 'm-sidebar-weather-condition', data.weather || '天气未知'));
   const when = data.updated ? new Date(data.updated * 1000).toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit' }) : '--:--';
   card.append(main,
    node('div', 'm-sidebar-weather-city', data.city || '未知地区'),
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
    if (payload && payload.error) {
     error = payload.error;
     if (payload.city || payload.temperature != null) data = payload;
    } else {
     data = payload || null;
     error = null;
    }
   }).catch(failure => {
    error = failure.message || '获取失败';
   }).finally(() => {
    busy = false;
    render();
    schedule(error ? RETRY : REFRESH);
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
