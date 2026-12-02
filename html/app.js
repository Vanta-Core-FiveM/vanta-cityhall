// vanta-cityhall page: IDs and licences, and the job centre. The server decides prices, who qualifies and
// which jobs are on offer; this page only shows what it sends and asks for one item or job by name.
(() => {
    const $ = (s) => document.querySelector(s);
    const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const IN_GAME = typeof window.GetParentResourceName === 'function';
    const post = (event, data) =>
        IN_GAME
            ? fetch(`https://${GetParentResourceName()}/${event}`, { method: 'POST', body: JSON.stringify(data || {}) })
                .then((r) => r.json()).catch(() => ({ error: 'error', message: 'Something went wrong' }))
            : Promise.resolve(window.CityhallPreview(event, data));

    const ICONS = {
        city: '<path d="M3 21h18"/><path d="M4 10h16"/><path d="m12 3 9 7H3Z"/><path d="M6 10v8M10 10v8M14 10v8M18 10v8"/>',
        card: '<rect x="2" y="5" width="20" height="14" rx="2"/><circle cx="8" cy="12" r="2"/><path d="M13 10h5M13 14h3"/>',
        car: '<path d="M5 17h14v-5l-2-5H7l-2 5Z"/><circle cx="7.5" cy="17" r="1.5"/><circle cx="16.5" cy="17" r="1.5"/><path d="M5 12h14"/>',
        shield: '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10Z"/>',
        briefcase: '<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M9 7V5a2 2 0 0 1 2-2h2a2 2 0 0 1 2 2v2"/><path d="M3 13h18"/>',
        x: '<path d="M18 6 6 18"/><path d="m6 6 12 12"/>',
    };
    const icon = (name) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${ICONS[name] || ICONS.card}</svg>`;
    const money = (n) => '$' + Math.round(Number(n) || 0).toLocaleString('en-US');
    const itemIcon = (item) => (item === 'driver_license' ? 'car' : item === 'weaponlicense' ? 'shield' : 'card');

    let state = null;
    let tab = 'licenses';
    let busy = false;
    let toastTimer;

    $('#logo').innerHTML = icon('city');
    $('.ch__close').innerHTML = icon('x');

    function toast(text, ok) {
        const el = $('#toast');
        el.textContent = text;
        el.className = `ch__toast ${ok ? 'is-ok' : 'is-error'}`;
        clearTimeout(toastTimer);
        toastTimer = setTimeout(() => el.classList.add('is-hidden'), 3500);
    }

    function render() {
        if (!state) return;
        $('#hall').textContent = state.hall || 'City Hall';
        $('#name').textContent = state.name || '';
        $('#job').textContent = state.job || '-';
        $('#moneyLabel').textContent = state.payWith === 'bank' ? 'Bank' : 'Cash';
        $('#money').textContent = money(state.money);
        document.querySelectorAll('#tabs [data-tab]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.tab === tab)));

        const list = $('#list');
        if (tab === 'licenses') {
            const rows = state.licenses || [];
            list.innerHTML = rows.map((l) => `
                <div class="ch__item">
                    <span class="v-avatar">${icon(itemIcon(l.item))}</span>
                    <div class="ch__text"><strong>${esc(l.label)}</strong><small>${l.available ? money(l.cost) : 'Not yet granted to you'}</small></div>
                    <button type="button" class="v-btn v-btn--primary" data-buy="${esc(l.item)}" ${l.available ? '' : 'disabled'}>Buy</button>
                </div>`).join('') || '<p class="ch__empty">Nothing on offer here</p>';
        } else {
            const rows = state.jobs || [];
            list.innerHTML = rows.map((j) => `
                <div class="ch__item ${j.current ? 'is-current' : ''}">
                    <span class="v-avatar">${icon('briefcase')}</span>
                    <div class="ch__text"><strong>${esc(j.label)}</strong><small>${money(j.pay)} per paycheck</small></div>
                    ${j.current
                        ? '<span class="v-chip v-chip--accent">Current</span>'
                        : `<button type="button" class="v-btn" data-job="${esc(j.name)}">Apply</button>`}
                </div>`).join('') || '<p class="ch__empty">No jobs on offer</p>';
        }
    }

    async function ask(event, data, okText) {
        if (busy) return;
        busy = true;
        const r = await post(event, data);
        busy = false;
        if (!r || r.error) return toast((r && r.message) || 'Something went wrong', false);
        state = r;
        render();
        toast(okText, true);
    }

    function open(d) {
        state = d;
        tab = 'licenses';
        $('#toast').classList.add('is-hidden');
        $('#ch').classList.remove('is-hidden');
        render();
    }
    function close() { $('#ch').classList.add('is-hidden'); state = null; }

    $('#ch').addEventListener('click', (e) => {
        if (e.target.closest('[data-close]')) return post('close');
        const t = e.target.closest('[data-tab]');
        if (t) { tab = t.dataset.tab; return render(); }
        const buy = e.target.closest('[data-buy]');
        if (buy && !buy.disabled) {
            const row = (state.licenses || []).find((l) => l.item === buy.dataset.buy);
            return ask('buy', { item: buy.dataset.buy }, `Bought: ${row ? row.label : buy.dataset.buy}`);
        }
        const job = e.target.closest('[data-job]');
        if (job) {
            const row = (state.jobs || []).find((j) => j.name === job.dataset.job);
            return ask('job', { name: job.dataset.job }, `You now work as: ${row ? row.label : job.dataset.job}`);
        }
    });
    window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !$('#ch').classList.contains('is-hidden')) post('close');
    });

    window.addEventListener('message', (e) => {
        const d = e.data || {};
        if (d.action === 'open') open(d.data || {});
        if (d.action === 'close') close();
    });

    // Outside the game: sample data so the layout can be checked in a normal browser.
    if (!IN_GAME) {
        document.body.style.background = 'linear-gradient(180deg, #4b5563, #1f2937)';
        const db = {
            hall: 'City Services', name: 'Jordan <b>Vale</b>', money: 840, payWith: 'cash', job: 'Civilian',
            licenses: [
                { item: 'driver_license', label: 'Driver License', cost: 50, available: true },
                { item: 'id_card', label: 'ID Card', cost: 50, available: true },
                { item: 'weaponlicense', label: 'Weapon License', cost: 50, available: false },
            ],
            jobs: [
                { name: 'bus', label: 'Bus', pay: 50 }, { name: 'unemployed', label: 'Civilian', pay: 10, current: true },
                { name: 'garbage', label: 'Garbage', pay: 50 }, { name: 'taxi', label: 'Taxi', pay: 50 },
                { name: 'tow', label: 'Towing', pay: 50 }, { name: 'trucker', label: 'Trucker', pay: 50 },
            ],
        };
        window.CityhallPreview = (event, data) => {
            if (event === 'close') { close(); setTimeout(() => open(db), 800); return {}; }
            if (event === 'buy') {
                const l = db.licenses.find((x) => x.item === data.item);
                if (!l || !l.available) return { error: 'not_allowed', message: "You don't have permission for this licence yet" };
                if (db.money < l.cost) return { error: 'no_money', message: `You don't have enough money, you need $${l.cost}` };
                db.money -= l.cost;
                return db;
            }
            if (event === 'job') {
                db.jobs.forEach((j) => { j.current = j.name === data.name; });
                db.job = (db.jobs.find((j) => j.current) || {}).label;
                return db;
            }
            return {};
        };
        open(db);
    }

    // Accent colour from vanta-core
    if (IN_GAME) {
        fetch(`https://${GetParentResourceName()}/vantaAccent`, { method: 'POST', body: '{}' })
            .then((r) => r.json())
            .then((d) => {
                if (d && typeof d.accent === 'string' && /^#[0-9a-f]{3,8}$/i.test(d.accent)) {
                    document.documentElement.style.setProperty('--v-accent', d.accent);
                }
            })
            .catch(() => {});
    }
})();
