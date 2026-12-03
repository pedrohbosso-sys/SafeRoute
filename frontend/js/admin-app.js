(function () {
  'use strict';

  const API_BASE = '/api';

  const state = {
    chronicSpots: [],
    occurrences: [],
    weather: { cities: [], rainAlerts: [] },
    history: [],
    chronicMap: null,
    chronicPin: null
  };

  function $(id) {
    return document.getElementById(id);
  }

  function escapeHtml(str) {
    return String(str || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  function showToast(msg) {
    const el = $('admin-toast');
    el.textContent = msg;
    el.classList.remove('hidden');
    $('admin-announcer').textContent = msg;
    clearTimeout(showToast._t);
    showToast._t = setTimeout(() => el.classList.add('hidden'), 3000);
  }

  async function apiFetch(path, options = {}) {
    const res = await fetch(`${API_BASE}${path}`, {
      headers: { 'Content-Type': 'application/json' },
      ...options
    });
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(data.error || `Erro HTTP ${res.status}`);
    return data;
  }

  async function loadAll() {
    const [chronic, occs, weather, history] = await Promise.all([
      apiFetch('/chronic-spots'),
      apiFetch('/occurrences?includeExpired=true'),
      apiFetch('/weather'),
      apiFetch('/history')
    ]);
    state.chronicSpots = chronic;
    state.occurrences = occs;
    state.weather = weather;
    state.history = history;

    $('kpi-chronic').textContent = chronic.filter((c) => c.ativo).length;
    $('kpi-occurrences').textContent = occs.filter((o) => o.status === 'ativo' || o.status === 'confirmado').length;
    $('kpi-rain').textContent = (weather.rainAlerts || []).filter((a) => a.ativo).length;

    renderChronicList();
    renderModerationTable();
    renderWeatherPanel();
    renderHistoryPanel();
  }

  function initChronicMap() {
    if (state.chronicMap || typeof L === 'undefined') return;
    state.chronicMap = L.map('admin-chronic-map').setView([-22.755, -47.335], 12);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '© OpenStreetMap'
    }).addTo(state.chronicMap);

    state.chronicPin = L.marker([-22.7391, -47.3314], { draggable: true }).addTo(state.chronicMap);
    const updateInputs = (lat, lng) => {
      $('chronic-lat').value = Number(lat).toFixed(6);
      $('chronic-lng').value = Number(lng).toFixed(6);
    };
    state.chronicPin.on('dragend', () => {
      const p = state.chronicPin.getLatLng();
      updateInputs(p.lat, p.lng);
    });
    state.chronicMap.on('click', (e) => {
      state.chronicPin.setLatLng(e.latlng);
      updateInputs(e.latlng.lat, e.latlng.lng);
    });
  }

  function renderChronicList() {
    const filterCity = $('filter-chronic-city').value;
    const list = filterCity === 'Todas'
      ? state.chronicSpots
      : state.chronicSpots.filter((s) => s.cidade === filterCity);

    const container = $('admin-chronic-list');
    if (!list.length) {
      container.innerHTML = '<p class="text-xs sr-text-muted">Nenhum local crônico cadastrado para este filtro.</p>';
      return;
    }

    container.innerHTML = list
      .map(
        (s) => `
        <article class="sr-card-alt rounded-xl p-3.5 space-y-2 border-l-4 ${s.ativo ? 'border-l-amber-400' : 'border-l-slate-500 opacity-65'}">
          <div class="flex items-start justify-between gap-2">
            <div>
              <div class="flex items-center gap-2 flex-wrap">
                <span class="px-2 py-0.5 rounded-full bg-amber-500/15 text-amber-300 text-[10px] font-extrabold uppercase">Risco ${escapeHtml(s.riscoNivel)}</span>
                <span class="text-xs font-bold text-[#4cd6fb]">${escapeHtml(s.cidade)}</span>
                <span class="text-[10px] sr-text-muted">• ${s.frequenciaAnual} alagamentos/ano</span>
              </div>
              <h4 class="text-sm font-extrabold mt-1">${escapeHtml(s.nomeTrecho)}</h4>
            </div>
            <span class="px-2 py-0.5 rounded text-[10px] font-bold ${s.ativo ? 'bg-emerald-500/15 text-emerald-400' : 'bg-slate-600/30 text-slate-300'}">${s.ativo ? 'Visível no Mobile' : 'Inativo'}</span>
          </div>
          <p class="text-xs sr-text-muted">${escapeHtml(s.causaPrincipal)}</p>
          <p class="text-[11px] sr-text-muted">Fonte: ${escapeHtml(s.fonteNoticia)} ${s.linkReferencia ? `• <a href="${escapeHtml(s.linkReferencia)}" target="_blank" rel="noopener" class="text-[#4cd6fb] underline">Abrir referência</a>` : ''}</p>
          <div class="flex items-center justify-end gap-2 pt-1">
            <button type="button" onclick="window.__editChronic(${s.id})" class="px-3 py-1 rounded-lg sr-card text-xs font-bold hover:border-[#4cd6fb]">Editar</button>
            <button type="button" onclick="window.__toggleChronic(${s.id}, ${!s.ativo})" class="px-3 py-1 rounded-lg sr-card text-xs font-bold">${s.ativo ? 'Ocultar do Mobile' : 'Ativar no Mobile'}</button>
            <button type="button" onclick="window.__deleteChronic(${s.id})" class="px-3 py-1 rounded-lg bg-red-500/15 text-red-400 text-xs font-bold">Excluir</button>
          </div>
        </article>`
      )
      .join('');
  }

  function renderModerationTable() {
    const q = ($('mod-search').value || '').toLowerCase();
    const list = state.occurrences.filter(
      (o) =>
        o.cidade.toLowerCase().includes(q) ||
        o.tipo.toLowerCase().includes(q) ||
        o.endereco.toLowerCase().includes(q) ||
        o.descricao.toLowerCase().includes(q)
    );

    const tbody = $('admin-mod-tbody');
    tbody.innerHTML = list
      .map(
        (o) => `
        <tr class="hover:bg-slate-800/40">
          <td class="p-3 font-bold uppercase">${escapeHtml(o.tipo)}</td>
          <td class="p-3">
            <p class="font-bold">${escapeHtml(o.endereco)}</p>
            <p class="text-[11px] sr-text-muted">${escapeHtml(o.cidade)}</p>
          </td>
          <td class="p-3 sr-text-muted">${escapeHtml(o.reporterName)}</td>
          <td class="p-3">
            <span class="text-emerald-400 font-bold">${o.confirmacoes || 0} conf.</span> •
            <span class="text-red-400">${o.denuncias || 0} den.</span>
          </td>
          <td class="p-3">
            <span class="px-2 py-0.5 rounded-full text-[10px] font-extrabold uppercase ${
              o.status === 'confirmado'
                ? 'bg-emerald-500/15 text-emerald-400'
                : o.status === 'removido' || o.status === 'expirado'
                  ? 'bg-slate-600/30 text-slate-300'
                  : 'bg-amber-500/15 text-amber-300'
            }">${escapeHtml(o.status)}</span>
          </td>
          <td class="p-3 text-right space-x-1 whitespace-nowrap">
            <button type="button" onclick="window.__modOcc(${o.id}, 'confirmado')" class="px-2.5 py-1 rounded-lg bg-emerald-500/15 text-emerald-400 font-bold">Aprovar</button>
            <button type="button" onclick="window.__modOcc(${o.id}, 'liberado')" class="px-2.5 py-1 rounded-lg bg-cyan-500/15 text-cyan-300 font-bold">Liberada</button>
            <button type="button" onclick="window.__modOcc(${o.id}, 'removido')" class="px-2.5 py-1 rounded-lg bg-red-500/15 text-red-400 font-bold">Remover</button>
          </td>
        </tr>`
      )
      .join('');
  }

  function renderWeatherPanel() {
    const alertsEl = $('admin-rain-alerts-list');
    const alerts = state.weather.rainAlerts || [];
    alertsEl.innerHTML = alerts.length
      ? alerts
          .map(
            (a) => `
          <div class="sr-card-alt rounded-xl p-3 flex items-start justify-between gap-2 border-l-4 border-l-red-500">
            <div>
              <p class="text-xs font-extrabold text-red-400">${escapeHtml(a.titulo)} (${a.precipitacaoMm} mm)</p>
              <p class="text-[11px] sr-text-muted">${escapeHtml(a.cidade)}</p>
              <p class="text-xs mt-1">${escapeHtml(a.mensagem)}</p>
            </div>
            <button type="button" onclick="window.__deleteRainAlert(${a.id})" class="px-2.5 py-1 rounded-lg bg-red-500/15 text-red-400 text-[11px] font-bold">Encerrar</button>
          </div>`
          )
          .join('')
      : '<p class="text-xs sr-text-muted">Nenhum alerta manual ativo.</p>';

    const grid = $('admin-weather-grid');
    grid.innerHTML = (state.weather.cities || [])
      .map(
        (c) => `
        <div class="sr-card-alt rounded-xl p-3 flex items-center justify-between">
          <div>
            <p class="text-xs font-extrabold">${escapeHtml(c.cidade)}</p>
            <p class="text-[11px] sr-text-muted">${escapeHtml(c.condicao)}</p>
            <p class="text-[10px] text-[#4cd6fb] mt-0.5">Chuva: ${c.precipitacaoMm}mm • Prob: ${c.probabilidadeChuva}%</p>
          </div>
          <p class="text-xl font-extrabold">${c.temperatura}°C</p>
        </div>`
      )
      .join('');
  }

  function renderHistoryPanel() {
    $('admin-history-list').innerHTML = state.history
      .map(
        (h) => `
        <div class="sr-card-alt rounded-xl p-3.5 space-y-1.5">
          <div class="flex items-center justify-between">
            <h4 class="text-sm font-extrabold">${escapeHtml(h.localNome)}</h4>
            <span class="text-xs font-bold text-[#4cd6fb]">${escapeHtml(h.cidade)}</span>
          </div>
          <p class="text-xs sr-text-muted">${escapeHtml(h.descricao)}</p>
          <div class="flex gap-4 text-xs pt-1">
            <span>Total: <strong>${h.quantidadeTotal}</strong></span>
            <span class="text-emerald-400">Confirmadas: <strong>${h.quantidadeConfirmadas}</strong></span>
            <span class="text-red-400">Contestadas: <strong>${h.quantidadeContestadas}</strong></span>
          </div>
        </div>`
      )
      .join('');
  }

  // Callbacks globais
  window.__editChronic = (id) => {
    const s = state.chronicSpots.find((item) => item.id === id);
    if (!s) return;
    $('chronic-id').value = s.id;
    $('chronic-city').value = s.cidade;
    $('chronic-risk').value = s.riscoNivel;
    $('chronic-name').value = s.nomeTrecho;
    $('chronic-bairro').value = s.bairro || '';
    $('chronic-freq').value = s.frequenciaAnual || 5;
    $('chronic-lat').value = s.latitude;
    $('chronic-lng').value = s.longitude;
    $('chronic-radius').value = s.raioMetros || 140;
    $('chronic-cause').value = s.causaPrincipal || '';
    $('chronic-source').value = s.fonteNoticia || '';
    $('chronic-link').value = s.linkReferencia || '';
    $('chronic-form-title').textContent = 'Editando Local Crônico';
    $('btn-reset-chronic').classList.remove('hidden');
    if (state.chronicMap && state.chronicPin) {
      state.chronicMap.setView([s.latitude, s.longitude], 14);
      state.chronicPin.setLatLng([s.latitude, s.longitude]);
    }
  };

  window.__toggleChronic = async (id, ativo) => {
    await apiFetch(`/chronic-spots/${id}`, {
      method: 'PUT',
      body: JSON.stringify({ ativo })
    });
    await loadAll();
    showToast(ativo ? 'Local ativado no App Mobile!' : 'Local ocultado do App Mobile.');
  };

  window.__deleteChronic = async (id) => {
    await apiFetch(`/chronic-spots/${id}`, { method: 'DELETE' });
    await loadAll();
    showToast('Local crônico removido.');
  };

  window.__modOcc = async (id, status) => {
    await apiFetch(`/occurrences/${id}/moderate`, {
      method: 'PATCH',
      body: JSON.stringify({ status })
    });
    await loadAll();
    showToast(`Ocorrência atualizada para "${status}".`);
  };

  window.__deleteRainAlert = async (id) => {
    await apiFetch(`/weather/alerts/${id}`, { method: 'DELETE' });
    await loadAll();
    showToast('Alerta de chuva encerrado.');
  };

  function bindEvents() {
    document.querySelectorAll('.admin-nav-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const target = btn.dataset.adminTab;
        document.querySelectorAll('.admin-nav-btn').forEach((b) => {
          const active = b.dataset.adminTab === target;
          b.className = `admin-nav-btn touch-target flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl text-xs whitespace-nowrap ${active ? 'font-bold sr-btn-primary' : 'font-semibold sr-card-alt'}`;
        });
        ['chronic', 'moderation', 'weather', 'history'].forEach((p) => {
          $(`panel-${p}`).classList.toggle('hidden', p !== target);
        });
        if (target === 'chronic' && state.chronicMap) {
          setTimeout(() => state.chronicMap.invalidateSize(), 50);
        }
      });
    });

    $('btn-reset-chronic').addEventListener('click', () => {
      $('form-chronic').reset();
      $('chronic-id').value = '';
      $('chronic-form-title').textContent = 'Cadastrar Local Crônico (Base Real / Notícias)';
      $('btn-reset-chronic').classList.add('hidden');
    });

    $('form-chronic').addEventListener('submit', async (e) => {
      e.preventDefault();
      const id = $('chronic-id').value;
      const payload = {
        cidade: $('chronic-city').value,
        riscoNivel: $('chronic-risk').value,
        nomeTrecho: $('chronic-name').value.trim(),
        bairro: $('chronic-bairro').value.trim(),
        frequenciaAnual: Number($('chronic-freq').value),
        latitude: Number($('chronic-lat').value),
        longitude: Number($('chronic-lng').value),
        raioMetros: Number($('chronic-radius').value),
        causaPrincipal: $('chronic-cause').value.trim(),
        fonteNoticia: $('chronic-source').value.trim(),
        linkReferencia: $('chronic-link').value.trim()
      };

      if (id) {
        await apiFetch(`/chronic-spots/${id}`, { method: 'PUT', body: JSON.stringify(payload) });
        showToast('Local crônico atualizado no Mobile!');
      } else {
        await apiFetch('/chronic-spots', { method: 'POST', body: JSON.stringify(payload) });
        showToast('Novo local crônico publicado no Mobile!');
      }
      $('btn-reset-chronic').click();
      await loadAll();
    });

    $('filter-chronic-city').addEventListener('change', renderChronicList);
    $('mod-search').addEventListener('input', renderModerationTable);

    $('form-rain-alert').addEventListener('submit', async (e) => {
      e.preventDefault();
      await apiFetch('/weather/alerts', {
        method: 'POST',
        body: JSON.stringify({
          cidade: $('rain-city').value,
          nivel: $('rain-level').value,
          precipitacaoMm: Number($('rain-mm').value),
          titulo: $('rain-title').value.trim(),
          mensagem: $('rain-msg').value.trim()
        })
      });
      await loadAll();
      showToast('Alerta de chuva publicado no Mobile!');
    });

    $('admin-theme-dark').addEventListener('click', () => {
      document.body.classList.remove('high-contrast');
      document.body.classList.add('dark-mode');
    });
    $('admin-theme-contrast').addEventListener('click', () => {
      document.body.classList.remove('dark-mode');
      document.body.classList.add('high-contrast');
    });
  }

  document.addEventListener('DOMContentLoaded', async () => {
    bindEvents();
    initChronicMap();
    await loadAll();
  });
})();
