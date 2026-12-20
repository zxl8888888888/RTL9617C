'use strict';

(function () {
    const root = document.getElementById('m-weather');
    if (!root) return;

    const endpoint = root.dataset.weatherUrl;
    if (!endpoint) return;

    const icon = document.getElementById('m-weather-icon');
    const temp = document.getElementById('m-weather-temp');
    const text = document.getElementById('m-weather-text');
    const meta = document.getElementById('m-weather-meta');
    const updated = document.getElementById('m-weather-updated');

    const STORAGE_KEY = 'myos-weather-v1';
    const REFRESH_MS = 30 * 60 * 1000;
    const RETRY_MS = 5 * 60 * 1000;
    let timer = null;
    let loading = false;
    let current = null;
    let savedAt = 0;

    function setTimer(delay) {
        if (timer) clearTimeout(timer);
        timer = setTimeout(function () { refresh(true); }, Math.max(1000, delay));
    }

    function readCache() {
        try {
            const value = JSON.parse(localStorage.getItem(STORAGE_KEY));
            if (value && value.data && value.data.ok === true && Number.isFinite(value.savedAt))
                return value;
        } catch (_) {}
        return null;
    }

    function writeCache(data, at) {
        try { localStorage.setItem(STORAGE_KEY, JSON.stringify({ savedAt: at, data: data })); } catch (_) {}
    }

    function isNumber(value) {
        return value != null && Number.isFinite(Number(value));
    }

    function timeText(ms) {
        try {
            return new Date(ms).toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit', hour12: false });
        } catch (_) {
            return '';
        }
    }

    function render(data, at) {
        current = data;
        icon.textContent = data.icon || '☁';
        temp.textContent = isNumber(data.temperature) ? Math.round(Number(data.temperature)) + '°' : '--°';
        text.textContent = data.weather || '本地天气';

        const details = [];
        if (data.city) details.push(data.city);
        if (isNumber(data.humidity)) details.push('湿度 ' + Math.round(Number(data.humidity)) + '%');
        if (isNumber(data.low) && isNumber(data.high))
            details.push(Math.round(Number(data.low)) + '° / ' + Math.round(Number(data.high)) + '°');
        meta.textContent = details.join(' · ') || '本地天气';

        const when = timeText(at);
        updated.textContent = (data.stale ? '刷新失败 · ' : '') + (when ? '更新于 ' + when : '');

        const tip = [];
        if (isNumber(data.apparent)) tip.push('体感 ' + Math.round(Number(data.apparent)) + '°');
        if (isNumber(data.wind)) tip.push('风速 ' + Math.round(Number(data.wind)) + ' km/h');
        if (isNumber(data.precipitation)) tip.push('降水 ' + Number(data.precipitation) + ' mm');
        tip.push('点击刷新本地天气');
        root.title = tip.join(' · ');
        root.setAttribute('aria-label', '本地天气 ' + (data.city || '') + ' ' + (data.weather || '') + ' ' +
            (isNumber(data.temperature) ? Math.round(Number(data.temperature)) + '°' : ''));
    }

    function showUnavailable(message) {
        if (current) {
            updated.textContent = '刷新失败，显示上次天气';
            return;
        }
        icon.textContent = '☁';
        temp.textContent = '--°';
        text.textContent = '本地天气';
        meta.textContent = message || '天气暂不可用';
        updated.textContent = '';
    }

    async function refresh(force) {
        if (loading) return;
        loading = true;
        root.classList.add('is-loading');
        if (timer) { clearTimeout(timer); timer = null; }
        try {
            const url = endpoint + (force ? (endpoint.includes('?') ? '&' : '?') + 'refresh=1' : '');
            const response = await fetch(url, { credentials: 'same-origin', cache: 'no-store' });
            if (!response.ok) throw new Error('HTTP ' + response.status);
            const data = await response.json();
            if (!data || data.ok !== true) throw new Error((data && data.error) || '天气暂不可用');
            savedAt = Date.now();
            render(data, savedAt);
            writeCache(data, savedAt);
            setTimer(REFRESH_MS);
        } catch (error) {
            showUnavailable(error && error.message);
            setTimer(RETRY_MS);
        } finally {
            loading = false;
            root.classList.remove('is-loading');
        }
    }

    const cached = readCache();
    if (cached) {
        savedAt = cached.savedAt;
        render(cached.data, savedAt);
        const remaining = REFRESH_MS - (Date.now() - savedAt);
        if (remaining > 0) setTimer(remaining);
        else refresh(true);
    } else {
        refresh(false);
    }

    root.addEventListener('click', function () { refresh(true); });

    document.addEventListener('visibilitychange', function () {
        if (!document.hidden && savedAt && Date.now() - savedAt >= REFRESH_MS && !loading) refresh(true);
    });
    window.addEventListener('online', function () {
        if (savedAt && Date.now() - savedAt >= REFRESH_MS && !loading) refresh(true);
    });
})();
