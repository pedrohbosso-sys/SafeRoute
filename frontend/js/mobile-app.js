(function () {
  'use strict';

  const API_BASE = '/api';

  const CITY_CENTERS = {
    'Todas': [-22.772, -47.335, 12],
    'Americana': [-22.7391, -47.3314, 14],
    "Santa Bárbara d'Oeste": [-22.7539, -47.4147, 14],
    'Nova Odessa': [-22.7794, -47.2952, 14],
    'Sumaré': [-22.8219, -47.2669, 14]
  };

  const TYPE_META = {
    alagamento: { label: 'Alagamento', color: '#E63946', badgeBg: 'bg-red-500/15 text-red-600 dark:text-red-300', icon: 'water' },
    enchente: { label: 'Enchente', color: '#2563EB', badgeBg: 'bg-blue-500/15 text-blue-600 dark:text-blue-300', icon: 'flood' },
    obra: { label: 'Obras na Pista', color: '#D97706', badgeBg: 'bg-amber-500/15 text-amber-600 dark:text-amber-300', icon: 'construction' },
    interdicao: { label: 'Interdição', color: '#9333EA', badgeBg: 'bg-purple-500/15 text-purple-600 dark:text-purple-300', icon: 'block' },
    outro: { label: 'Outro Risco', color: '#64748B', badgeBg: 'bg-slate-500/15 text-slate-600 dark:text-slate-300', icon: 'warning' }
  };

  const GRAVIDADE_LABEL = {
    lamina: "Lâmina d'água (< 10cm)",
    medio: 'Nível Médio (meia roda)',
    grave: 'Grave / Intransitável'
  };

  const state = {
    token: localStorage.getItem('sr_token') || null,
    user: JSON.parse(localStorage.getItem('sr_user') || 'null'),
    anonymous: localStorage.getItem('sr_anonymous') === 'true',
    currentScreen: 'auth',
    selectedCity: 'Todas',
    occurrences: [],
    chronicSpots: [],
    history: [],
    weather: { cities: [], rainAlerts: [], hasHighRainRisk: false },
    selectedOccurrenceId: null,
    userGps: { lat: -22.7391, lng: -47.3314, label: 'Centro, Americana - SP' },
    reportType: 'alagamento',
    reportCoords: { lat: -22.7426, lng: -47.3264 },
    reportPhotoDataUrl: null,
    routeMode: 'carro',
    routeOrigin: { lat: -22.7391, lng: -47.3314, label: 'Centro, Americana - SP' },
    routeDest: { lat: -22.8225, lng: -47.2740, label: 'Vila Diva, Sumaré - SP' },
    calculatedRoutes: [],
    activeRoute: null,
    navStepIndex: 0,
    a11y: JSON.parse(localStorage.getItem('sr_a11y') || '{"theme":"light","font":"normal","tts":false,"pcdRoute":false,"reducedMotion":false}')
  };

  // Mapas Leaflet e Grupos de Camadas
  const maps = {
    main: null,
    route: null,
    report: null,
    layers: {
      occurrences: null,
      chronic: null,
      rain: null,
      routes: null,
      routeLines: null,
      reportPin: null
    }
  };

  // ============================================================
  // Helpers Gerais, Toast e Acessibilidade (TTS + ARIA)
  // ============================================================
  function $(id) {
    return document.getElementById(id);
  }

  function showToast(msg, duration = 3000) {
    const el = $('app-toast');
    if (!el) return;
    el.textContent = msg;
    el.classList.remove('hidden');
    announce(msg);
    clearTimeout(showToast._timer);
    showToast._timer = setTimeout(() => el.classList.add('hidden'), duration);
  }

  function announce(msg) {
    const el = $('sr-announcer');
    if (el) el.textContent = msg;
  }

  function speak(text, force = false) {
    if (!force && !state.a11y.tts) return;
    if (!('speechSynthesis' in window)) return;
    try {
      window.speechSynthesis.cancel();
      const utter = new SpeechSynthesisUtterance(text);
      utter.lang = 'pt-BR';
      utter.rate = 1.02;
      window.speechSynthesis.speak(utter);
    } catch {
      // ignora se bloqueado pelo navegador
    }
  }

  function formatTimeAgo(iso) {
    const diffMin = Math.max(1, Math.round((Date.now() - new Date(iso).getTime()) / 60000));
    if (diffMin < 60) return `há ${diffMin} min`;
    const h = Math.floor(diffMin / 60);
    if (h < 24) return `há ${h}h`;
    return `há ${Math.floor(h / 24)}d`;
  }

  function escapeHtml(str) {
    return String(str || '')
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;');
  }

  async function apiFetch(path, options = {}) {
    const headers = Object.assign({ 'Content-Type': 'application/json' }, options.headers || {});
    if (state.token) headers.Authorization = `Bearer ${state.token}`;
    const res = await fetch(`${API_BASE}${path}`, Object.assign({}, options, { headers }));
    const data = await res.json().catch(() => ({}));
    if (!res.ok) {
      throw new Error(data.error || `Erro HTTP ${res.status}`);
    }
    return data;
  }

  // ============================================================
  // Acessibilidade PCD
  // ============================================================
  function applyA11ySettings() {
    const body = document.body;
    body.classList.remove('dark-mode', 'high-contrast', 'font-lg', 'font-xl', 'reduced-motion');
    if (state.a11y.theme === 'dark') body.classList.add('dark-mode');
    if (state.a11y.theme === 'contrast') body.classList.add('high-contrast');
    if (state.a11y.font === 'lg') body.classList.add('font-lg');
    if (state.a11y.font === 'xl') body.classList.add('font-xl');
    if (state.a11y.reducedMotion) body.classList.add('reduced-motion');

    document.querySelectorAll('.theme-btn').forEach((b) => {
      const active = b.dataset.theme === state.a11y.theme;
      b.className = `theme-btn touch-target py-2 rounded-xl text-xs font-bold ${active ? 'sr-btn-primary' : 'sr-card-alt'}`;
    });
    document.querySelectorAll('.font-btn').forEach((b) => {
      const active = b.dataset.font === state.a11y.font;
      b.className = `font-btn touch-target py-2 rounded-xl text-xs font-bold ${active ? 'sr-btn-primary' : 'sr-card-alt'}`;
    });

    if ($('toggle-tts')) $('toggle-tts').checked = Boolean(state.a11y.tts);
    if ($('toggle-pcd-route')) $('toggle-pcd-route').checked = Boolean(state.a11y.pcdRoute);
    if ($('toggle-reduced-motion')) $('toggle-reduced-motion').checked = Boolean(state.a11y.reducedMotion);

    if (state.a11y.pcdRoute && state.routeMode !== 'pcd') {
      setRouteMode('pcd');
    }

    localStorage.setItem('sr_a11y', JSON.stringify(state.a11y));
  }

  // ============================================================
  // Navegação entre Telas
  // ============================================================
  function showScreen(screenName, updateHash = true) {
    state.currentScreen = screenName;
    const isAuth = screenName === 'auth';

    $('screen-auth').classList.toggle('hidden', !isAuth);
    $('screen-auth').classList.toggle('flex', isAuth);
    $('app-shell').classList.toggle('hidden', isAuth);
    $('app-shell').classList.toggle('flex', !isAuth);

    const screens = ['map', 'routes', 'report', 'confirm', 'community', 'profile'];
    screens.forEach((name) => {
      const el = $(`screen-${name}`);
      if (el) el.classList.toggle('hidden', name !== screenName);
    });

    // Atualiza barra inferior
    const navKey = screenName === 'confirm' ? 'community' : screenName;
    document.querySelectorAll('.nav-tab').forEach((btn) => {
      const isActive = btn.dataset.nav === navKey;
      btn.classList.toggle('text-[#00B4D8]', isActive);
      btn.classList.toggle('font-bold', isActive);
      btn.classList.toggle('sr-text-muted', !isActive);
      btn.classList.toggle('font-semibold', !isActive);
      btn.setAttribute('aria-current', isActive ? 'page' : 'false');
    });

    if (updateHash && !isAuth) {
      window.location.hash = `#${screenName}`;
    }

    if (screenName === 'map') {
      setTimeout(() => {
        initMainMap();
        if (maps.main) maps.main.invalidateSize();
        renderMainMapLayers();
      }, 60);
    } else if (screenName === 'routes') {
      setTimeout(() => {
        initRouteMap();
        if (maps.route) maps.route.invalidateSize();
        renderRoutesOnMap();
      }, 60);
    } else if (screenName === 'report') {
      checkReportAuthGate();
      setTimeout(() => {
        initReportMiniMap();
        if (maps.report) maps.report.invalidateSize();
      }, 60);
    } else if (screenName === 'community') {
      renderCommunityPanels();
    } else if (screenName === 'profile') {
      renderProfileCard();
    }
  }

  // ============================================================
  // Autenticação (Tela 1)
  // ============================================================
  function updateHeaderUser() {
    if (state.user) {
      const initials = state.user.nome
        .split(' ')
        .map((p) => p[0])
        .slice(0, 2)
        .join('')
        .toUpperCase();
      $('header-avatar-initials').textContent = initials || 'SR';
    } else {
      $('header-avatar-initials').textContent = 'AN';
    }
  }

  async function handleLoginSubmit(email, senha) {
    $('auth-error').classList.add('hidden');
    try {
      const data = await apiFetch('/auth/login', {
        method: 'POST',
        body: JSON.stringify({ email, senha })
      });
      state.token = data.token;
      state.user = data.user;
      state.anonymous = false;
      localStorage.setItem('sr_token', data.token);
      localStorage.setItem('sr_user', JSON.stringify(data.user));
      localStorage.setItem('sr_anonymous', 'false');
      if (data.user.acessibilidadePcd) {
        state.a11y.pcdRoute = true;
        applyA11ySettings();
      }
      updateHeaderUser();
      await loadAllData();
      showScreen('map');
      showToast(`Bem-vindo(a), ${data.user.nome}!`);
      speak(`Bem-vindo ao SafeRoute, ${data.user.nome}.`);
    } catch (err) {
      $('auth-error').textContent = err.message;
      $('auth-error').classList.remove('hidden');
    }
  }

  async function handleRegisterSubmit(e) {
    e.preventDefault();
    $('auth-error').classList.add('hidden');
    try {
      const payload = {
        nome: $('reg-name').value.trim(),
        email: $('reg-email').value.trim(),
        senha: $('reg-password').value,
        cargo: $('reg-cargo').value,
        endereco: $('reg-city').value,
        acessibilidadePcd: $('reg-pcd').checked
      };
      const data = await apiFetch('/auth/register', {
        method: 'POST',
        body: JSON.stringify(payload)
      });
      state.token = data.token;
      state.user = data.user;
      state.anonymous = false;
      localStorage.setItem('sr_token', data.token);
      localStorage.setItem('sr_user', JSON.stringify(data.user));
      localStorage.setItem('sr_anonymous', 'false');
      if (payload.acessibilidadePcd) {
        state.a11y.pcdRoute = true;
        state.a11y.tts = true;
        applyA11ySettings();
      }
      updateHeaderUser();
      await loadAllData();
      showScreen('map');
      showToast('Cadastro realizado! Você já pode reportar ocorrências.');
    } catch (err) {
      $('auth-error').textContent = err.message;
      $('auth-error').classList.remove('hidden');
    }
  }

  // ============================================================
  // Carregamento de Dados (API Backend)
  // ============================================================
  async function loadAllData() {
    try {
      const [occData, chronicData, weatherData, historyData] = await Promise.all([
        apiFetch('/occurrences'),
        apiFetch('/chronic-spots?onlyActive=true'),
        apiFetch('/weather'),
        apiFetch('/history')
      ]);
      state.occurrences = occData;
      state.chronicSpots = chronicData;
      state.weather = weatherData;
      state.history = historyData;

      renderWeatherUI();
      renderMainMapLayers();
      renderMapOccurrencesList();
      renderCommunityPanels();
    } catch (err) {
      console.error('Erro ao sincronizar dados:', err);
      showToast('Aviso: falha parcial ao sincronizar com o servidor.');
    }
  }

  // ============================================================
  // Clima & Alertas de Chuva
  // ============================================================
  function renderWeatherUI() {
    const cities = state.weather.cities || [];
    const targetCity = state.selectedCity === 'Todas' ? 'Americana' : state.selectedCity;
    const cityInfo = cities.find((c) => c.cidade === targetCity) || cities[0];

    if (cityInfo) {
      $('weather-pill').innerHTML = `
        <span class="material-symbols-outlined text-[13px]">${cityInfo.icone || 'cloud'}</span>
        <span>${cityInfo.temperatura}°C • ${cityInfo.probabilidadeChuva}%</span>
      `;
      $('stat-rain-prob').textContent = `${cityInfo.probabilidadeChuva}%`;
    }

    const activeAlerts = state.weather.rainAlerts || [];
    const hasAlert = activeAlerts.length > 0 || state.weather.hasHighRainRisk;
    $('rain-badge-dot').classList.toggle('hidden', !hasAlert);

    if (hasAlert) {
      const topAlert = activeAlerts[0] || {
        titulo: `Risco de Chuva Forte em ${targetCity}`,
        mensagem: `Precipitação prevista (${cityInfo?.probabilidadeChuva || 80}%). Evite vias crônicas de alagamento.`,
        precipitacaoMm: cityInfo?.precipitacaoMm || 20
      };
      $('rain-alert-banner').classList.remove('hidden');
      $('rain-alert-title').textContent = topAlert.titulo;
      $('rain-alert-msg').textContent = topAlert.mensagem;
      $('rain-alert-mm').textContent = `${topAlert.precipitacaoMm || cityInfo?.precipitacaoMm || 0} mm`;
    } else {
      $('rain-alert-banner').classList.add('hidden');
    }

    // Modal detalhado de clima
    const modalBody = $('weather-modal-body');
    if (modalBody) {
      const alertsHtml = activeAlerts.length
        ? activeAlerts
            .map(
              (a) => `
              <div class="p-3 rounded-xl bg-red-500/15 border border-red-500/40">
                <p class="text-xs font-extrabold text-red-500">${escapeHtml(a.titulo)}</p>
                <p class="text-[11px] sr-text-muted mt-0.5">${escapeHtml(a.cidade)}</p>
                <p class="text-xs mt-1">${escapeHtml(a.mensagem)}</p>
              </div>`
            )
            .join('')
        : '<p class="text-xs sr-text-muted">Nenhum alerta extraordinário de Defesa Civil ativo no momento.</p>';

      const citiesHtml = cities
        .map(
          (c) => `
          <div class="sr-card-alt rounded-xl p-3 flex items-center justify-between">
            <div class="flex items-center gap-2.5">
              <span class="material-symbols-outlined text-[24px] ${c.alertaChuva ? 'text-red-500' : 'text-[#00B4D8]'}">${c.icone}</span>
              <div>
                <p class="text-xs font-extrabold">${escapeHtml(c.cidade)}</p>
                <p class="text-[11px] sr-text-muted">${escapeHtml(c.condicao)} • Chuva: ${c.precipitacaoMm}mm (${c.probabilidadeChuva}%)</p>
              </div>
            </div>
            <div class="text-right">
              <p class="text-base font-extrabold">${c.temperatura}°C</p>
              <p class="text-[10px] sr-text-muted">Umid. ${c.umidade}%</p>
            </div>
          </div>`
        )
        .join('');

      modalBody.innerHTML = `
        <div class="space-y-2">
          <h3 class="text-xs font-extrabold uppercase tracking-wider sr-text-muted">Sistema de Alertas de Chuva</h3>
          ${alertsHtml}
        </div>
        <div class="space-y-2 pt-2">
          <h3 class="text-xs font-extrabold uppercase tracking-wider sr-text-muted">Previsão nas 4 Cidades (Open-Meteo)</h3>
          ${citiesHtml}
        </div>
      `;
    }
  }

  // ============================================================
  // Mapas Leaflet (Tela 2, 3 e 4)
  // ============================================================
  function createPinIcon(color, iconName, pulse = false) {
    if (typeof L === 'undefined') return null;
    return L.divIcon({
      className: 'sr-custom-pin',
      html: `<div style="position:relative;display:flex;align-items:center;justify-content:center;width:32px;height:32px;border-radius:9999px;background:${color};color:#fff;border:2px solid #fff;box-shadow:0 3px 10px rgba(0,0,0,0.4);">
        ${pulse ? `<span style="position:absolute;inset:-4px;border-radius:9999px;border:2px solid ${color};opacity:0.65;"></span>` : ''}
        <span class="material-symbols-outlined" style="font-size:17px;">${iconName}</span>
      </div>`,
      iconSize: [32, 32],
      iconAnchor: [16, 16]
    });
  }

  function initMainMap() {
    if (maps.main || typeof L === 'undefined') return;
    const [lat, lng, zoom] = CITY_CENTERS[state.selectedCity] || CITY_CENTERS.Todas;
    maps.main = L.map('main-map', { zoomControl: true }).setView([lat, lng], zoom);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '© OpenStreetMap'
    }).addTo(maps.main);

    maps.layers.occurrences = L.layerGroup().addTo(maps.main);
    maps.layers.chronic = L.layerGroup().addTo(maps.main);
    maps.layers.rain = L.layerGroup().addTo(maps.main);
    maps.layers.routes = L.layerGroup().addTo(maps.main);
  }

  function renderMainMapLayers() {
    const filteredOccs = getFilteredOccurrences();
    const filteredChronic = getFilteredChronicSpots();

    $('stat-active-occ').textContent = filteredOccs.filter((o) => o.status === 'ativo' || o.status === 'confirmado').length;
    $('stat-chronic-spots').textContent = filteredChronic.length;

    if (!maps.main || typeof L === 'undefined') return;

    maps.layers.occurrences.clearLayers();
    maps.layers.chronic.clearLayers();
    maps.layers.rain.clearLayers();
    maps.layers.routes.clearLayers();

    // Camada 1: Ocorrências Ativas
    if ($('layer-occurrences')?.checked) {
      filteredOccs.forEach((occ) => {
        if (occ.status === 'liberado' || occ.status === 'expirado' || occ.status === 'removido') return;
        const meta = TYPE_META[occ.tipo] || TYPE_META.outro;
        const marker = L.marker([occ.latitude, occ.longitude], {
          icon: createPinIcon(meta.color, meta.icon, occ.gravidade === 'grave')
        });
        marker.bindPopup(`
          <div style="min-width:190px;font-family:sans-serif;">
            <strong style="color:${meta.color};">${meta.label} (${occ.cidade})</strong><br/>
            <span style="font-size:12px;font-weight:700;">${escapeHtml(occ.endereco)}</span><br/>
            <span style="font-size:11px;color:#475569;">${escapeHtml(occ.descricao)}</span><br/>
            <button onclick="window.__openConfirm(${occ.id})" style="margin-top:6px;padding:4px 10px;border-radius:8px;background:#0A5C6B;color:#fff;border:none;font-size:11px;font-weight:700;cursor:pointer;">Confirmar / Ver Detalhes</button>
          </div>
        `);
        marker.addTo(maps.layers.occurrences);
      });
    }

    // Camada 2: Locais Crônicos de Alagamento (Cadastrados via Web Admin)
    if ($('layer-chronic')?.checked) {
      filteredChronic.forEach((spot) => {
        const radius = spot.raioMetros || 130;
        const circle = L.circle([spot.latitude, spot.longitude], {
          color: '#F59E0B',
          fillColor: '#F59E0B',
          fillOpacity: 0.22,
          weight: 2,
          dashArray: '4 4',
          radius
        });
        const pin = L.marker([spot.latitude, spot.longitude], {
          icon: createPinIcon('#D97706', 'flood', false)
        });
        const popupHtml = `
          <div style="min-width:200px;font-family:sans-serif;">
            <strong style="color:#D97706;">Ponto Crônico (${escapeHtml(spot.cidade)})</strong><br/>
            <span style="font-size:12px;font-weight:700;">${escapeHtml(spot.nomeTrecho)}</span><br/>
            <span style="font-size:11px;color:#475569;">${escapeHtml(spot.causaPrincipal)}</span><br/>
            <span style="font-size:10px;color:#0A5C6B;display:block;margin-top:4px;">Fonte: ${escapeHtml(spot.fonteNoticia)}</span>
          </div>
        `;
        circle.bindPopup(popupHtml);
        pin.bindPopup(popupHtml);
        circle.addTo(maps.layers.chronic);
        pin.addTo(maps.layers.chronic);
      });
    }

    // Camada 3: Radar de Chuvas (Ribeirão Quilombo / Córrego Capuava)
    if ($('layer-rain')?.checked && (state.weather.hasHighRainRisk || (state.weather.rainAlerts || []).length > 0)) {
      const rainZones = [
        { lat: -22.743, lng: -47.330, r: 1600, label: 'Núcleo de Chuva • Bacia Ribeirão Quilombo (Americana)' },
        { lat: -22.755, lng: -47.415, r: 1400, label: 'Monitoramento Chuva • SBO' },
        { lat: -22.783, lng: -47.295, r: 1300, label: 'Monitoramento Chuva • Córrego Capuava (N. Odessa)' },
        { lat: -22.822, lng: -47.271, r: 1500, label: 'Monitoramento Chuva • Vila Diva (Sumaré)' }
      ];
      rainZones.forEach((z) => {
        L.circle([z.lat, z.lng], {
          color: '#00B4D8',
          fillColor: '#00B4D8',
          fillOpacity: 0.14,
          weight: 1,
          radius: z.r
        }).bindPopup(z.label).addTo(maps.layers.rain);
      });
    }

    // Camada 4: Rota Ativa (se calculada)
    if ($('layer-routes')?.checked && state.calculatedRoutes.length > 0) {
      const top = state.activeRoute || state.calculatedRoutes[0];
      if (top && top.coords) {
        L.polyline(top.coords, {
          color: top.blockingCount === 0 ? '#10B981' : '#EF4444',
          weight: 5,
          opacity: 0.9
        }).addTo(maps.layers.routes);
      }
    }

    // Marcador GPS do usuário
    L.circleMarker([state.userGps.lat, state.userGps.lng], {
      radius: 8,
      color: '#ffffff',
      weight: 3,
      fillColor: '#00B4D8',
      fillOpacity: 1
    }).bindPopup('Sua localização atual').addTo(maps.layers.occurrences);
  }

  function getFilteredOccurrences() {
    if (state.selectedCity === 'Todas') return state.occurrences;
    return state.occurrences.filter((o) => o.cidade === state.selectedCity);
  }

  function getFilteredChronicSpots() {
    if (state.selectedCity === 'Todas') return state.chronicSpots;
    return state.chronicSpots.filter((s) => s.cidade === state.selectedCity);
  }

  function renderMapOccurrencesList() {
    const container = $('map-occurrences-list');
    const items = getFilteredOccurrences().filter((o) => o.status === 'ativo' || o.status === 'confirmado').slice(0, 4);
    if (!items.length) {
      container.innerHTML = `<div class="sr-card rounded-xl p-4 text-center text-xs sr-text-muted">Nenhuma ocorrência ativa registrada para ${escapeHtml(state.selectedCity)}.</div>`;
      return;
    }

    container.innerHTML = items.map((occ) => renderOccurrenceCardHtml(occ)).join('');
  }

  function renderOccurrenceCardHtml(occ) {
    const meta = TYPE_META[occ.tipo] || TYPE_META.outro;
    const statusBadge =
      occ.status === 'liberado'
        ? '<span class="px-2 py-0.5 rounded-full bg-emerald-500/15 text-emerald-600 dark:text-emerald-300 text-[10px] font-bold">Via Liberada</span>'
        : occ.status === 'expirado'
          ? '<span class="px-2 py-0.5 rounded-full bg-slate-500/20 sr-text-muted text-[10px] font-bold">Expirada</span>'
          : `<span class="px-2 py-0.5 rounded-full ${meta.badgeBg} text-[10px] font-bold">${meta.label} • ${GRAVIDADE_LABEL[occ.gravidade] || occ.gravidade}</span>`;

    return `
      <article class="sr-card rounded-2xl p-3.5 shadow-sm space-y-2 cursor-pointer hover:border-[#00B4D8] transition" onclick="window.__openConfirm(${occ.id})" tabindex="0" role="button" aria-label="Abrir detalhes de ${escapeHtml(meta.label)} em ${escapeHtml(occ.endereco)}">
        <div class="flex items-center justify-between gap-2">
          ${statusBadge}
          <span class="text-[11px] sr-text-muted font-medium">${formatTimeAgo(occ.dataOcorrencia)}</span>
        </div>
        <div>
          <h3 class="text-sm font-extrabold leading-snug">${escapeHtml(occ.endereco)}</h3>
          <p class="text-[11px] font-semibold text-[#00B4D8]">${escapeHtml(occ.cidade)} • Confiabilidade ${occ.confiabilidade || 80}%</p>
        </div>
        <p class="text-xs sr-text-muted line-clamp-2">${escapeHtml(occ.descricao)}</p>
        <div class="flex items-center justify-between pt-1 text-[11px] sr-text-muted">
          <span class="inline-flex items-center gap-1"><span class="material-symbols-outlined text-[14px] text-emerald-500">thumb_up</span> ${occ.confirmacoes || 0} confirmações</span>
          <span class="text-[#00B4D8] font-bold">Confirmar / Desvio →</span>
        </div>
      </article>
    `;
  }

  // ============================================================
  // Tela 3: Escolha de Rota & Navegação Ativa
  // ============================================================
  function initRouteMap() {
    if (maps.route || typeof L === 'undefined') return;
    maps.route = L.map('route-map').setView([-22.772, -47.31], 12);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '© OpenStreetMap'
    }).addTo(maps.route);
    maps.layers.routeLines = L.layerGroup().addTo(maps.route);
  }

  function setRouteMode(mode) {
    state.routeMode = mode;
    document.querySelectorAll('.mode-btn').forEach((btn) => {
      const active = btn.dataset.mode === mode;
      btn.className = `mode-btn touch-target py-2 rounded-xl text-xs font-bold flex flex-col items-center justify-center gap-0.5 ${active ? 'sr-btn-primary' : 'sr-card-alt'}`;
    });
  }

  async function calculateRoutes() {
    const originLabel = $('route-origin').value.trim() || state.routeOrigin.label;
    const destLabel = $('route-destination').value.trim() || state.routeDest.label;

    // Tenta resolver destino se digitado manualmente sem clicar na sugestão
    try {
      const places = await apiFetch(`/places/search?q=${encodeURIComponent(destLabel)}`);
      if (places.length > 0 && destLabel !== state.routeDest.label) {
        state.routeDest = { lat: places[0].lat, lng: places[0].lng, label: `${places[0].name} (${places[0].city})` };
      }
    } catch {
      // mantém coordenadas atuais
    }

    $('routes-list').innerHTML = '<div class="sr-card rounded-xl p-4 text-center text-xs font-semibold">Calculando rotas e verificando alagamentos em tempo real...</div>';

    try {
      const data = await apiFetch('/routes/calculate', {
        method: 'POST',
        body: JSON.stringify({
          origin: Object.assign({}, state.routeOrigin, { label: originLabel }),
          destination: Object.assign({}, state.routeDest, { label: destLabel }),
          mode: state.routeMode
        })
      });

      state.calculatedRoutes = data.routes || [];
      state.activeRoute = state.calculatedRoutes[0] || null;

      if (data.safeRouteWarning) {
        $('rn08-warning').classList.remove('hidden');
        $('rn08-warning-text').textContent = data.warningMessage;
        speak(data.warningMessage);
      } else {
        $('rn08-warning').classList.add('hidden');
      }

      renderRoutesList();
      renderRoutesOnMap();
      renderMainMapLayers();
    } catch (err) {
      $('routes-list').innerHTML = `<div class="sr-card rounded-xl p-4 text-xs text-red-500 font-bold">Erro ao calcular rota: ${escapeHtml(err.message)}</div>`;
    }
  }

  function renderRoutesList() {
    const list = $('routes-list');
    if (!state.calculatedRoutes.length) {
      list.innerHTML = '<div class="sr-card rounded-xl p-4 text-xs sr-text-muted text-center">Toque em "Calcular Rotas Seguras" para gerar opções.</div>';
      return;
    }

    list.innerHTML = state.calculatedRoutes
      .map((r, idx) => {
        const isSafe = r.blockingCount === 0;
        const selected = state.activeRoute && state.activeRoute.id === r.id;
        const badgeClass = isSafe
          ? 'bg-emerald-500/15 text-emerald-600 dark:text-emerald-300'
          : 'bg-red-500/15 text-red-600 dark:text-red-300';
        const hazardSummary = r.hazards.length
          ? r.hazards.map((h) => `${h.titulo} (${h.distanceMeters}m)`).join(', ')
          : 'Nenhum ponto de alagamento ou interdição detectado';

        return `
          <div class="sr-card rounded-2xl p-3.5 space-y-2.5 ${selected ? 'border-2 border-[#00B4D8]' : ''}" onclick="window.__selectRoute(${idx})">
            <div class="flex items-center justify-between gap-2">
              <span class="px-2.5 py-0.5 rounded-full ${badgeClass} text-[10px] font-extrabold">${escapeHtml(r.statusBadge)}</span>
              ${r.recommended ? '<span class="px-2 py-0.5 rounded-full bg-[#00B4D8]/20 text-[#00B4D8] text-[10px] font-extrabold">Mais Segura</span>' : ''}
            </div>
            <div class="flex items-baseline justify-between">
              <div>
                <span class="text-xl font-extrabold">${r.durationMin} min</span>
                <span class="text-xs sr-text-muted ml-1.5">• ${r.distanceKm} km</span>
              </div>
              <span class="text-[11px] font-bold text-[#00B4D8]">${state.routeMode === 'pcd' ? 'Modo PCD Acessível' : state.routeMode.toUpperCase()}</span>
            </div>
            <p class="text-xs font-semibold">${escapeHtml(r.viaLabel)}</p>
            <p class="text-[11px] sr-text-muted">${escapeHtml(hazardSummary)}</p>
            <button type="button" onclick="event.stopPropagation(); window.__startNavigation(${idx})" class="touch-target w-full py-2.5 rounded-xl sr-btn-primary text-xs font-extrabold flex items-center justify-center gap-1.5">
              <span class="material-symbols-outlined text-[18px]">navigation</span>
              <span>Iniciar Navegação</span>
            </button>
          </div>
        `;
      })
      .join('');
  }

  function renderRoutesOnMap() {
    if (!maps.route || typeof L === 'undefined') return;
    maps.layers.routeLines.clearLayers();

    const bounds = [];

    // Ocorrências e pontos crônicos no mapa de rota
    state.occurrences.forEach((o) => {
      if (o.status !== 'ativo' && o.status !== 'confirmado') return;
      const meta = TYPE_META[o.tipo] || TYPE_META.outro;
      L.circleMarker([o.latitude, o.longitude], {
        radius: 7,
        color: '#fff',
        weight: 2,
        fillColor: meta.color,
        fillOpacity: 0.95
      }).bindPopup(`${meta.label}: ${escapeHtml(o.endereco)}`).addTo(maps.layers.routeLines);
    });

    state.chronicSpots.forEach((s) => {
      L.circle([s.latitude, s.longitude], {
        radius: s.raioMetros || 120,
        color: '#F59E0B',
        fillColor: '#F59E0B',
        fillOpacity: 0.2,
        weight: 1.5
      }).addTo(maps.layers.routeLines);
    });

    state.calculatedRoutes.forEach((r) => {
      const isSelected = state.activeRoute && state.activeRoute.id === r.id;
      const isSafe = r.blockingCount === 0;
      const color = isSafe ? '#10B981' : '#EF4444';
      const line = L.polyline(r.coords, {
        color,
        weight: isSelected ? 6 : 3.5,
        opacity: isSelected ? 0.95 : 0.45,
        dashArray: isSafe ? null : '8 6'
      }).addTo(maps.layers.routeLines);
      r.coords.forEach((c) => bounds.push(c));
      if (isSelected) line.bringToFront();
    });

    if (bounds.length >= 2) {
      maps.route.fitBounds(bounds, { padding: [24, 24] });
    }
  }

  function startNavigation(routeIndex) {
    const route = state.calculatedRoutes[routeIndex] || state.calculatedRoutes[0];
    if (!route) return;
    state.activeRoute = route;
    state.navStepIndex = 0;
    $('active-nav-panel').classList.remove('hidden');
    updateActiveNavStep();
    renderRoutesOnMap();
    const msg = `Navegação iniciada para ${state.routeDest.label}. Duração estimada ${route.durationMin} minutos.`;
    showToast(msg);
    speak(msg, true);
  }

  function updateActiveNavStep() {
    if (!state.activeRoute) return;
    const steps = state.activeRoute.steps && state.activeRoute.steps.length
      ? state.activeRoute.steps
      : [{ instruction: `Siga em direção a ${state.routeDest.label}`, distanceMeters: Math.round(state.activeRoute.distanceKm * 1000) }];
    const idx = Math.min(state.navStepIndex, steps.length - 1);
    const step = steps[idx];
    $('nav-step-instruction').textContent = step.instruction;
    $('nav-step-meta').textContent = `Trecho ${idx + 1} de ${steps.length} • ${step.distanceMeters} m • ${state.activeRoute.durationMin} min restantes`;

    // RF15: Alerta durante navegação se houver risco próximo ou chuva
    const hasHazards = state.activeRoute.hazards && state.activeRoute.hazards.length > 0;
    if (hasHazards || state.weather.hasHighRainRisk) {
      const alertText = hasHazards
        ? `Atenção: ${state.activeRoute.hazards[0].titulo} a ${state.activeRoute.hazards[0].distanceMeters}m da rota.`
        : 'Alerta de chuva na região: mantenha velocidade reduzida.';
      $('nav-proximity-alert').classList.remove('hidden');
      $('nav-proximity-text').textContent = alertText;
    } else {
      $('nav-proximity-alert').classList.add('hidden');
    }
  }

  // ============================================================
  // Tela 4: Reportar Ocorrência (RF11, RF12, RN01, RN02)
  // ============================================================
  function checkReportAuthGate() {
    const authed = Boolean(state.token && state.user);
    $('report-auth-gate').classList.toggle('hidden', authed);
    $('form-report').classList.toggle('hidden', !authed);
  }

  function initReportMiniMap() {
    if (maps.report || typeof L === 'undefined') return;
    maps.report = L.map('report-mini-map').setView([state.reportCoords.lat, state.reportCoords.lng], 14);
    L.tileLayer('https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png', {
      attribution: '© OpenStreetMap'
    }).addTo(maps.report);

    maps.layers.reportPin = L.marker([state.reportCoords.lat, state.reportCoords.lng], { draggable: true }).addTo(maps.report);
    maps.layers.reportPin.on('dragend', () => {
      const pos = maps.layers.reportPin.getLatLng();
      state.reportCoords = { lat: Number(pos.lat.toFixed(6)), lng: Number(pos.lng.toFixed(6)) };
      $('report-gps-coords').textContent = `Lat ${state.reportCoords.lat}, Lng ${state.reportCoords.lng}`;
    });
    maps.report.on('click', (e) => {
      state.reportCoords = { lat: Number(e.latlng.lat.toFixed(6)), lng: Number(e.latlng.lng.toFixed(6)) };
      maps.layers.reportPin.setLatLng([state.reportCoords.lat, state.reportCoords.lng]);
      $('report-gps-coords').textContent = `Lat ${state.reportCoords.lat}, Lng ${state.reportCoords.lng}`;
    });
  }

  async function submitOccurrence(e) {
    e.preventDefault();
    const gravidade = document.querySelector('input[name="gravidade"]:checked')?.value || 'medio';
    const payload = {
      tipo: state.reportType,
      gravidade,
      cidade: $('report-city').value,
      endereco: $('report-address').value.trim(),
      latitude: state.reportCoords.lat,
      longitude: state.reportCoords.lng,
      descricao: $('report-description').value.trim(),
      validadeHoras: Number($('report-validity').value),
      evidenciaUrl: state.reportPhotoDataUrl
    };

    try {
      const created = await apiFetch('/occurrences', {
        method: 'POST',
        body: JSON.stringify(payload)
      });
      $('form-report').reset();
      $('report-photo-preview').classList.add('hidden');
      state.reportPhotoDataUrl = null;
      await loadAllData();
      showScreen('map');
      if (maps.main) maps.main.setView([created.latitude, created.longitude], 15);
      showToast('Ocorrência registrada e publicada no mapa!');
      speak(`Alerta de ${created.tipo} publicado em ${created.cidade}.`);
    } catch (err) {
      showToast(err.message);
    }
  }

  // ============================================================
  // Tela 5: Confirmar Ocorrência & Comunidade / Histórico
  // ============================================================
  function openConfirmScreen(occId) {
    const occ = state.occurrences.find((o) => o.id === occId);
    if (!occ) return;
    state.selectedOccurrenceId = occId;

    const meta = TYPE_META[occ.tipo] || TYPE_META.outro;
    $('confirm-detail-card').innerHTML = `
      <div class="flex items-center justify-between gap-2">
        <span class="px-2.5 py-1 rounded-full ${meta.badgeBg} text-[11px] font-extrabold inline-flex items-center gap-1">
          <span class="material-symbols-outlined text-[14px]">${meta.icon}</span>
          ${meta.label} • ${escapeHtml(GRAVIDADE_LABEL[occ.gravidade] || occ.gravidade)}
        </span>
        <span class="text-[11px] sr-text-muted">${formatTimeAgo(occ.dataOcorrencia)}</span>
      </div>
      <div>
        <h2 class="text-base font-extrabold">${escapeHtml(occ.endereco)}</h2>
        <p class="text-xs font-semibold text-[#00B4D8]">${escapeHtml(occ.cidade)} • Reportado por ${escapeHtml(occ.reporterName)}</p>
      </div>
      ${occ.evidenciaUrl ? `<img src="${occ.evidenciaUrl}" alt="Evidência enviada" class="w-full max-h-44 object-cover rounded-xl" />` : ''}
      <p class="text-xs leading-relaxed">${escapeHtml(occ.descricao)}</p>
      <div class="sr-card-alt rounded-xl p-2.5 flex items-center justify-between text-[11px]">
        <span>Confiabilidade: <strong>${occ.confiabilidade || 80}%</strong></span>
        <span>Expira em: <strong>${occ.validadeRestanteMin || 0} min</strong></span>
        <span>Status: <strong class="uppercase">${escapeHtml(occ.status)}</strong></span>
      </div>
    `;

    $('confirm-count-label').textContent = `(${occ.confirmacoes || 0} votos)`;
    $('cleared-count-label').textContent = `Via liberada (${occ.liberacoes || 0})`;

    const validations = occ.validacoes || [];
    $('confirm-validations-list').innerHTML = validations.length
      ? validations
          .map(
            (v) => `
          <div class="sr-card-alt rounded-xl p-2.5 flex items-start gap-2 text-xs">
            <span class="material-symbols-outlined text-[17px] ${v.tipo === 'oficial' ? 'text-[#00B4D8]' : v.tipo === 'liberacao' ? 'text-emerald-500' : v.tipo === 'denuncia' ? 'text-red-500' : 'text-amber-500'}">verified_user</span>
            <div class="min-w-0 flex-1">
              <p class="font-bold">${escapeHtml(v.autor)} <span class="font-normal sr-text-muted">• ${formatTimeAgo(v.tempo)}</span></p>
              <p class="text-[11px] sr-text-muted">${escapeHtml(v.texto)}</p>
            </div>
          </div>`
          )
          .join('')
      : '<p class="text-xs sr-text-muted">Nenhuma validação adicional ainda.</p>';

    showScreen('confirm');
  }

  async function sendConfirmationAction(action, descricao = '') {
    if (!state.token || !state.user) {
      showToast('Faça login para confirmar, liberar ou denunciar ocorrências (RN01).');
      showScreen('auth');
      return;
    }
    try {
      await apiFetch(`/occurrences/${state.selectedOccurrenceId}/confirm`, {
        method: 'POST',
        body: JSON.stringify({ action, descricao })
      });
      await loadAllData();
      openConfirmScreen(state.selectedOccurrenceId);
      const feedback =
        action === 'confirmar'
          ? 'Confirmação registrada! Validade estendida.'
          : action === 'liberar'
            ? 'Obrigado! Informação de via liberada registrada.'
            : action === 'denunciar'
              ? 'Denúncia registrada para revisão (RF20).'
              : 'Atualização adicionada.';
      showToast(feedback);
    } catch (err) {
      showToast(err.message);
    }
  }

  function renderCommunityPanels() {
    // 1. Feed em Tempo Real
    const feedEl = $('comm-panel-feed');
    const occs = getFilteredOccurrences();
    feedEl.innerHTML = occs.length
      ? occs.map((o) => renderOccurrenceCardHtml(o)).join('')
      : '<div class="sr-card rounded-xl p-4 text-center text-xs sr-text-muted">Nenhuma ocorrência nesta cidade.</div>';

    // 2. Pontos Crônicos (Sincronizados do Painel Web)
    const chronicEl = $('comm-panel-chronic');
    const spots = getFilteredChronicSpots();
    chronicEl.innerHTML = spots.length
      ? spots
          .map(
            (s) => `
          <article class="sr-card rounded-2xl p-3.5 space-y-2 border-l-4 border-l-amber-500">
            <div class="flex items-center justify-between gap-2">
              <span class="px-2 py-0.5 rounded-full bg-amber-500/15 text-amber-600 dark:text-amber-300 text-[10px] font-extrabold uppercase">Risco ${escapeHtml(s.riscoNivel)} • ${s.frequenciaAnual}x/ano</span>
              <span class="text-[11px] font-bold text-[#00B4D8]">${escapeHtml(s.cidade)}</span>
            </div>
            <h3 class="text-sm font-extrabold">${escapeHtml(s.nomeTrecho)}</h3>
            <p class="text-xs sr-text-muted">${escapeHtml(s.causaPrincipal)}</p>
            <div class="text-[10px] sr-text-muted flex items-center justify-between gap-2 pt-1">
              <span class="truncate">Fonte: ${escapeHtml(s.fonteNoticia)}</span>
              ${s.linkReferencia ? `<a href="${escapeHtml(s.linkReferencia)}" target="_blank" rel="noopener" class="text-[#00B4D8] font-bold underline flex-shrink-0">Notícia</a>` : ''}
            </div>
          </article>`
          )
          .join('')
      : '<div class="sr-card rounded-xl p-4 text-center text-xs sr-text-muted">Nenhum local crônico cadastrado para este filtro.</div>';

    // 3. Histórico (RF19)
    const histEl = $('comm-panel-history');
    const hist = state.selectedCity === 'Todas' ? state.history : state.history.filter((h) => h.cidade === state.selectedCity);
    histEl.innerHTML = hist.length
      ? hist
          .map(
            (h) => `
          <article class="sr-card rounded-2xl p-3.5 space-y-1.5">
            <div class="flex items-center justify-between">
              <h3 class="text-sm font-extrabold">${escapeHtml(h.localNome)}</h3>
              <span class="text-[11px] font-bold text-[#00B4D8]">${escapeHtml(h.cidade)}</span>
            </div>
            <p class="text-xs sr-text-muted">${escapeHtml(h.descricao)}</p>
            <div class="grid grid-cols-3 gap-1.5 pt-1 text-center text-[11px]">
              <div class="sr-card-alt rounded-lg py-1.5"><strong>${h.quantidadeTotal}</strong><br/><span class="text-[10px] sr-text-muted">Total</span></div>
              <div class="sr-card-alt rounded-lg py-1.5 text-emerald-500"><strong>${h.quantidadeConfirmadas}</strong><br/><span class="text-[10px] sr-text-muted">Confirmadas</span></div>
              <div class="sr-card-alt rounded-lg py-1.5 text-red-500"><strong>${h.quantidadeContestadas}</strong><br/><span class="text-[10px] sr-text-muted">Contestadas</span></div>
            </div>
          </article>`
          )
          .join('')
      : '<div class="sr-card rounded-xl p-4 text-center text-xs sr-text-muted">Sem registros históricos para este filtro.</div>';
  }

  function renderProfileCard() {
    const card = $('profile-user-card');
    if (state.user) {
      card.innerHTML = `
        <div class="flex items-center gap-3 min-w-0">
          <div class="w-12 h-12 rounded-full bg-gradient-to-br from-[#0A5C6B] to-[#00B4D8] text-white font-extrabold flex items-center justify-center flex-shrink-0">
            ${escapeHtml($('header-avatar-initials').textContent)}
          </div>
          <div class="min-w-0">
            <p class="text-sm font-extrabold truncate">${escapeHtml(state.user.nome)}</p>
            <p class="text-xs sr-text-muted truncate">${escapeHtml(state.user.email)}</p>
            <p class="text-[11px] font-bold text-[#00B4D8] mt-0.5">${escapeHtml(state.user.cargo.toUpperCase())} • ${state.user.pontos || 0} pts</p>
          </div>
        </div>
      `;
    } else {
      card.innerHTML = `
        <div class="flex items-center justify-between w-full gap-2">
          <div>
            <p class="text-sm font-extrabold">Visitante (Modo Anônimo)</p>
            <p class="text-xs sr-text-muted">Entre para reportar e validar ocorrências</p>
          </div>
          <button type="button" onclick="window.__goAuth()" class="px-3 py-2 rounded-xl sr-btn-primary text-xs font-bold">Entrar</button>
        </div>
      `;
    }
  }

  // ============================================================
  // Eventos de Autocomplete de Busca (RF04)
  // ============================================================
  function setupPlaceSearch(inputEl, resultsEl, onSelect) {
    let timer = null;
    inputEl.addEventListener('input', () => {
      clearTimeout(timer);
      const q = inputEl.value.trim();
      if (q.length < 2) {
        resultsEl.classList.add('hidden');
        return;
      }
      timer = setTimeout(async () => {
        try {
          const places = await apiFetch(`/places/search?q=${encodeURIComponent(q)}`);
          if (!places.length) {
            resultsEl.classList.add('hidden');
            return;
          }
          resultsEl.innerHTML = places
            .map(
              (p, i) => `
              <button type="button" data-idx="${i}" class="w-full text-left px-3.5 py-2.5 hover:bg-cyan-500/10 flex items-center justify-between gap-2 text-xs">
                <div class="min-w-0">
                  <p class="font-bold truncate">${escapeHtml(p.name)}</p>
                  <p class="text-[10px] sr-text-muted truncate">${escapeHtml(p.neighborhood)} • ${escapeHtml(p.city)}</p>
                </div>
                <span class="material-symbols-outlined text-[16px] text-[#00B4D8]">north_east</span>
              </button>`
            )
            .join('');
          resultsEl.classList.remove('hidden');
          resultsEl.querySelectorAll('button').forEach((btn) => {
            btn.addEventListener('click', () => {
              const chosen = places[Number(btn.dataset.idx)];
              resultsEl.classList.add('hidden');
              onSelect(chosen);
            });
          });
        } catch {
          resultsEl.classList.add('hidden');
        }
      }, 220);
    });
  }

  // ============================================================
  // Exposição Segura de Callbacks Globais e Bind de Eventos
  // ============================================================
  window.__openConfirm = openConfirmScreen;
  window.__selectRoute = (idx) => {
    state.activeRoute = state.calculatedRoutes[idx];
    renderRoutesList();
    renderRoutesOnMap();
  };
  window.__startNavigation = startNavigation;
  window.__goAuth = () => showScreen('auth');

  function bindEvents() {
    // Tabs Auth
    $('tab-login-btn').addEventListener('click', () => {
      $('form-login').classList.remove('hidden');
      $('form-register').classList.add('hidden');
      $('tab-login-btn').classList.add('sr-btn-primary');
      $('tab-login-btn').classList.remove('sr-text-muted');
      $('tab-register-btn').classList.remove('sr-btn-primary');
      $('tab-register-btn').classList.add('sr-text-muted');
    });
    $('tab-register-btn').addEventListener('click', () => {
      $('form-register').classList.remove('hidden');
      $('form-login').classList.add('hidden');
      $('tab-register-btn').classList.add('sr-btn-primary');
      $('tab-register-btn').classList.remove('sr-text-muted');
      $('tab-login-btn').classList.remove('sr-btn-primary');
      $('tab-login-btn').classList.add('sr-text-muted');
    });

    $('toggle-login-pass').addEventListener('click', () => {
      const inp = $('login-password');
      inp.type = inp.type === 'password' ? 'text' : 'password';
    });

    $('form-login').addEventListener('submit', (e) => {
      e.preventDefault();
      handleLoginSubmit($('login-email').value, $('login-password').value);
    });
    $('btn-demo-driver').addEventListener('click', () => {
      handleLoginSubmit('motorista@saferoute.com.br', '123456');
    });
    $('form-register').addEventListener('submit', handleRegisterSubmit);

    $('btn-anonymous-access').addEventListener('click', async () => {
      state.anonymous = true;
      state.token = null;
      state.user = null;
      localStorage.setItem('sr_anonymous', 'true');
      localStorage.removeItem('sr_token');
      localStorage.removeItem('sr_user');
      updateHeaderUser();
      await loadAllData();
      showScreen('map');
      showToast('Modo consulta anônima ativo (RN01).');
    });

    // Navegação inferior
    document.querySelectorAll('.nav-tab').forEach((btn) => {
      btn.addEventListener('click', () => showScreen(btn.dataset.nav));
    });

    // Botões do Header & Atalhos
    $('btn-header-profile').addEventListener('click', () => showScreen('profile'));
    $('btn-fab-report').addEventListener('click', () => showScreen('report'));
    $('btn-go-community').addEventListener('click', () => showScreen('community'));
    $('btn-cancel-report').addEventListener('click', () => showScreen('map'));
    $('btn-gate-go-login').addEventListener('click', () => showScreen('auth'));
    $('btn-back-from-confirm').addEventListener('click', () => showScreen('map'));

    // Filtro de Cidades (RPT)
    document.querySelectorAll('.city-chip').forEach((chip) => {
      chip.addEventListener('click', () => {
        state.selectedCity = chip.dataset.city;
        document.querySelectorAll('.city-chip').forEach((c) => {
          const active = c.dataset.city === state.selectedCity;
          c.className = `city-chip px-3 py-1.5 rounded-full text-xs whitespace-nowrap ${active ? 'font-bold sr-btn-primary' : 'font-semibold sr-card'}`;
        });
        const coords = CITY_CENTERS[state.selectedCity] || CITY_CENTERS.Todas;
        if (maps.main) maps.main.setView([coords[0], coords[1]], coords[2]);
        renderWeatherUI();
        renderMainMapLayers();
        renderMapOccurrencesList();
        renderCommunityPanels();
      });
    });

    // Camadas do mapa
    ['layer-occurrences', 'layer-chronic', 'layer-rain', 'layer-routes'].forEach((id) => {
      $(id).addEventListener('change', renderMainMapLayers);
    });

    // GPS Center
    $('btn-gps-center').addEventListener('click', () => {
      if ('geolocation' in navigator) {
        navigator.geolocation.getCurrentPosition(
          (pos) => {
            state.userGps = {
              lat: Number(pos.coords.latitude.toFixed(6)),
              lng: Number(pos.coords.longitude.toFixed(6)),
              label: 'Localização GPS Atual'
            };
            if (maps.main) maps.main.setView([state.userGps.lat, state.userGps.lng], 15);
            renderMainMapLayers();
            showToast('GPS centralizado na sua posição atual.');
          },
          () => {
            if (maps.main) maps.main.setView([state.userGps.lat, state.userGps.lng], 14);
            showToast('GPS simulado em Americana - SP (permissão indisponível).');
          },
          { timeout: 3000 }
        );
      } else if (maps.main) {
        maps.main.setView([state.userGps.lat, state.userGps.lng], 14);
      }
    });

    // Autocomplete de busca no mapa e rotas
    setupPlaceSearch($('map-search-input'), $('map-search-results'), (place) => {
      $('map-search-input').value = `${place.name} (${place.city})`;
      state.routeDest = { lat: place.lat, lng: place.lng, label: `${place.name}, ${place.city}` };
      $('route-destination').value = state.routeDest.label;
      showScreen('routes');
      calculateRoutes();
    });

    setupPlaceSearch($('route-destination'), $('route-dest-suggestions'), (place) => {
      state.routeDest = { lat: place.lat, lng: place.lng, label: `${place.name}, ${place.city}` };
      $('route-destination').value = state.routeDest.label;
    });

    // Modos de transporte e cálculo de rota
    document.querySelectorAll('.mode-btn').forEach((btn) => {
      btn.addEventListener('click', () => setRouteMode(btn.dataset.mode));
    });
    $('btn-route-use-gps').addEventListener('click', () => {
      state.routeOrigin = Object.assign({}, state.userGps);
      $('route-origin').value = state.userGps.label;
      showToast('Origem definida para GPS atual.');
    });
    $('btn-calculate-routes').addEventListener('click', calculateRoutes);

    // Navegação Ativa
    $('btn-stop-nav').addEventListener('click', () => {
      $('active-nav-panel').classList.add('hidden');
      showToast('Navegação encerrada.');
      speak('Navegação encerrada.');
    });
    $('btn-nav-next-step').addEventListener('click', () => {
      state.navStepIndex += 1;
      updateActiveNavStep();
      speak($('nav-step-instruction').textContent);
    });
    $('btn-nav-recalc').addEventListener('click', () => {
      calculateRoutes();
      showToast('Rota recalculada evitando áreas comprometidas!');
    });

    // Tela 4: Reportar Ocorrência
    document.querySelectorAll('.report-type-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        state.reportType = btn.dataset.type;
        document.querySelectorAll('.report-type-btn').forEach((b) => {
          const active = b.dataset.type === state.reportType;
          b.classList.toggle('border-2', active);
          b.classList.toggle('border-[#00B4D8]', active);
          b.classList.toggle('bg-[#00B4D8]/10', active);
        });
      });
    });

    $('report-city').addEventListener('change', () => {
      const coords = CITY_CENTERS[$('report-city').value];
      if (coords) {
        state.reportCoords = { lat: coords[0], lng: coords[1] };
        if (maps.report && maps.layers.reportPin) {
          maps.report.setView([coords[0], coords[1]], 14);
          maps.layers.reportPin.setLatLng([coords[0], coords[1]]);
        }
      }
    });

    $('report-photo').addEventListener('change', (e) => {
      const file = e.target.files?.[0];
      if (!file) return;
      const reader = new FileReader();
      reader.onload = () => {
        state.reportPhotoDataUrl = reader.result;
        $('report-photo-preview').src = reader.result;
        $('report-photo-preview').classList.remove('hidden');
      };
      reader.readAsDataURL(file);
    });

    $('form-report').addEventListener('submit', submitOccurrence);

    // Tela 5: Confirmar / Liberar / Denunciar / Atualizar / Desvio
    $('btn-confirm-active').addEventListener('click', () => sendConfirmationAction('confirmar'));
    $('btn-confirm-cleared').addEventListener('click', () => sendConfirmationAction('liberar'));
    $('btn-report-incorrect').addEventListener('click', () => sendConfirmationAction('denunciar'));
    $('btn-send-update-note').addEventListener('click', () => {
      const txt = $('input-update-note').value.trim();
      if (!txt) return;
      $('input-update-note').value = '';
      sendConfirmationAction('atualizar', txt);
    });
    $('btn-calc-detour-from-confirm').addEventListener('click', () => {
      const occ = state.occurrences.find((o) => o.id === state.selectedOccurrenceId);
      if (occ) {
        state.routeOrigin = Object.assign({}, state.userGps);
        state.routeDest = {
          lat: occ.latitude + 0.012,
          lng: occ.longitude + 0.012,
          label: `Destino após ${occ.endereco}`
        };
        $('route-destination').value = state.routeDest.label;
      }
      showScreen('routes');
      calculateRoutes();
    });
    $('btn-speak-occurrence').addEventListener('click', () => {
      const occ = state.occurrences.find((o) => o.id === state.selectedOccurrenceId);
      if (occ) {
        speak(`${occ.tipo} em ${occ.cidade}, ${occ.endereco}. ${occ.descricao}. Confiabilidade de ${occ.confiabilidade} por cento.`, true);
      }
    });

    // Sub-abas Comunidade
    document.querySelectorAll('.comm-tab-btn').forEach((btn) => {
      btn.addEventListener('click', () => {
        const tab = btn.dataset.commTab;
        document.querySelectorAll('.comm-tab-btn').forEach((b) => {
          const active = b.dataset.commTab === tab;
          b.className = `comm-tab-btn py-2 rounded-lg text-xs ${active ? 'font-bold sr-btn-primary' : 'font-semibold sr-text-muted'}`;
        });
        $('comm-panel-feed').classList.toggle('hidden', tab !== 'feed');
        $('comm-panel-chronic').classList.toggle('hidden', tab !== 'chronic');
        $('comm-panel-history').classList.toggle('hidden', tab !== 'history');
      });
    });

    // Modais Clima & Acessibilidade
    $('btn-open-weather-modal').addEventListener('click', () => $('weather-modal').classList.remove('hidden'));
    $('btn-close-weather-modal').addEventListener('click', () => $('weather-modal').classList.add('hidden'));
    $('btn-open-a11y').addEventListener('click', () => $('a11y-modal').classList.remove('hidden'));
    $('btn-auth-a11y').addEventListener('click', () => $('a11y-modal').classList.remove('hidden'));
    $('btn-close-a11y-modal').addEventListener('click', () => $('a11y-modal').classList.add('hidden'));

    // Controles de Acessibilidade PCD
    document.querySelectorAll('.theme-btn').forEach((b) => {
      b.addEventListener('click', () => {
        state.a11y.theme = b.dataset.theme;
        applyA11ySettings();
      });
    });
    document.querySelectorAll('.font-btn').forEach((b) => {
      b.addEventListener('click', () => {
        state.a11y.font = b.dataset.font;
        applyA11ySettings();
      });
    });
    $('toggle-tts').addEventListener('change', (e) => {
      state.a11y.tts = e.target.checked;
      applyA11ySettings();
      if (state.a11y.tts) speak('Leitura automática por voz ativada.', true);
    });
    $('toggle-pcd-route').addEventListener('change', (e) => {
      state.a11y.pcdRoute = e.target.checked;
      applyA11ySettings();
    });
    $('toggle-reduced-motion').addEventListener('change', (e) => {
      state.a11y.reducedMotion = e.target.checked;
      applyA11ySettings();
    });

    const speakSummaryFn = () => {
      const activeCount = state.occurrences.filter((o) => o.status === 'ativo' || o.status === 'confirmado').length;
      const rainMsg = state.weather.hasHighRainRisk ? 'Atenção, há alerta de chuva ativa na região.' : 'Sem chuva forte no momento.';
      speak(`Resumo SafeRoute: ${activeCount} ocorrências ativas e ${state.chronicSpots.length} pontos crônicos monitorados. ${rainMsg}`, true);
    };
    $('btn-speak-summary').addEventListener('click', speakSummaryFn);
    $('btn-modal-speak').addEventListener('click', speakSummaryFn);
    $('btn-voice-search').addEventListener('click', speakSummaryFn);
    $('btn-speak-rain-alert').addEventListener('click', () => {
      speak(`${$('rain-alert-title').textContent}. ${$('rain-alert-msg').textContent}`, true);
    });

    $('btn-logout').addEventListener('click', () => {
      state.token = null;
      state.user = null;
      state.anonymous = false;
      localStorage.removeItem('sr_token');
      localStorage.removeItem('sr_user');
      localStorage.removeItem('sr_anonymous');
      showScreen('auth', false);
      showToast('Você saiu da conta.');
    });
  }

  // ============================================================
  // Inicialização
  // ============================================================
  async function init() {
    applyA11ySettings();
    bindEvents();
    updateHeaderUser();

    if (state.token || state.anonymous) {
      await loadAllData();
      const hashScreen = (window.location.hash || '#map').replace('#', '');
      const valid = ['map', 'routes', 'report', 'community', 'profile'];
      showScreen(valid.includes(hashScreen) ? hashScreen : 'map');
    } else {
      showScreen('auth', false);
    }
  }

  document.addEventListener('DOMContentLoaded', init);
})();
