/**
 * Servidor Backend - SafeRoute
 * Navegação Inteligente e Colaborativa (Americana, SBO, Nova Odessa e Sumaré)
 * Porta Dedicada: 3003
 */

const express = require('express');
const cors = require('cors');
const path = require('path');
const fs = require('fs');
const crypto = require('crypto');
const {
  CITIES,
  REGIONAL_PLACES,
  hashPassword,
  createInitialDb
} = require('./data/seed');
const { registerCommunityVote } = require('./occurrence_votes');

const app = express();
const PORT = process.env.PORT || 3003;
const DB_FILE = path.join(__dirname, 'data', 'db.json');
const TOKEN_SECRET = process.env.TOKEN_SECRET || 'saferoute_local_secret_key_2026';

app.use(cors());
app.use(express.json({ limit: '5mb' }));
const FLUTTER_WEB_DIR = path.join(__dirname, '..', 'flutter_app', 'build', 'web');
if (fs.existsSync(FLUTTER_WEB_DIR)) {
  app.use(express.static(FLUTTER_WEB_DIR));
  app.get(['/admin', '/admin.html'], (req, res) => {
    res.sendFile(path.join(FLUTTER_WEB_DIR, 'index.html'));
  });
}
app.use(express.static(path.join(__dirname, '..', 'frontend')));

// ============================================================
// Persistência JSON (compatível zero-config; schema.sql pronto para PostgreSQL/PostGIS)
// ============================================================
function loadDb() {
  try {
    if (fs.existsSync(DB_FILE)) {
      const raw = fs.readFileSync(DB_FILE, 'utf-8');
      const parsed = JSON.parse(raw);
      if (parsed && Array.isArray(parsed.users) && Array.isArray(parsed.occurrences)) {
        return parsed;
      }
    }
  } catch (err) {
    console.warn('Falha ao ler db.json, recriando base inicial:', err.message);
  }
  const initial = createInitialDb();
  saveDb(initial);
  return initial;
}

function saveDb(data) {
  fs.mkdirSync(path.dirname(DB_FILE), { recursive: true });
  fs.writeFileSync(DB_FILE, JSON.stringify(data, null, 2), 'utf-8');
}

let db = loadDb();

// ============================================================
// Autenticação com token assinado (HMAC)
// ============================================================
function signToken(user) {
  const payload = Buffer.from(JSON.stringify({ id: user.id, email: user.email, cargo: user.cargo, iat: Date.now() })).toString('base64url');
  const sig = crypto.createHmac('sha256', TOKEN_SECRET).update(payload).digest('base64url');
  return `${payload}.${sig}`;
}

function verifyToken(token) {
  if (!token || !token.includes('.')) return null;
  const [payload, sig] = token.split('.');
  const expected = crypto.createHmac('sha256', TOKEN_SECRET).update(payload).digest('base64url');
  if (sig !== expected) return null;
  try {
    const decoded = JSON.parse(Buffer.from(payload, 'base64url').toString('utf-8'));
    return db.users.find((u) => u.id === decoded.id) || null;
  } catch {
    return null;
  }
}

function sanitizeUser(user) {
  if (!user) return null;
  const { senha, ...safe } = user;
  return safe;
}

function getAuthUser(req) {
  const authHeader = req.headers.authorization || '';
  const token = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : null;
  return verifyToken(token);
}

function requireAuth(req, res, next) {
  const user = getAuthUser(req);
  if (!user) {
    return res.status(401).json({ error: 'Autenticação necessária (RN01). Faça login para publicar ou confirmar ocorrências.' });
  }
  req.user = user;
  next();
}

// ============================================================
// Utilitários Geográficos & Expiração (RF18 / RN05 / RN03)
// ============================================================
function toRad(deg) {
  return (deg * Math.PI) / 180;
}

function haversineMeters(lat1, lng1, lat2, lng2) {
  const R = 6371000;
  const dLat = toRad(lat2 - lat1);
  const dLng = toRad(lng2 - lng1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) * Math.cos(toRad(lat2)) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
  return 2 * R * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function distancePointToSegmentMeters(pLat, pLng, aLat, aLng, bLat, bLng) {
  const cosLat = Math.cos(toRad((aLat + bLat) / 2));
  const px = pLng * cosLat;
  const py = pLat;
  const ax = aLng * cosLat;
  const ay = aLat;
  const bx = bLng * cosLat;
  const by = bLat;

  const dx = bx - ax;
  const dy = by - ay;
  if (dx === 0 && dy === 0) return haversineMeters(pLat, pLng, aLat, aLng);

  let t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy);
  t = Math.max(0, Math.min(1, t));
  const projLng = (ax + t * dx) / cosLat;
  const projLat = ay + t * dy;
  return haversineMeters(pLat, pLng, projLat, projLng);
}

function minDistanceToPolylineMeters(lat, lng, coords) {
  if (!coords || coords.length === 0) return Infinity;
  if (coords.length === 1) return haversineMeters(lat, lng, coords[0][0], coords[0][1]);
  let min = Infinity;
  for (let i = 0; i < coords.length - 1; i++) {
    const d = distancePointToSegmentMeters(lat, lng, coords[i][0], coords[i][1], coords[i + 1][0], coords[i + 1][1]);
    if (d < min) min = d;
  }
  return min;
}

function expireOldOccurrences() {
  const nowMs = Date.now();
  let changed = false;
  db.occurrences.forEach((occ) => {
    if ((occ.status === 'ativo' || occ.status === 'confirmado') && new Date(occ.validade).getTime() <= nowMs) {
      occ.status = 'expirado';
      changed = true;
    }
  });
  if (changed) saveDb(db);
}

function enrichOccurrence(occ, userId) {
  const nowMs = Date.now();
  const validadeMs = new Date(occ.validade).getTime();
  const remainingMin = Math.max(0, Math.round((validadeMs - nowMs) / 60000));
  const conf = occ.confirmacoes || 0;
  const den = occ.denuncias || 0;
  const lib = occ.liberacoes || 0;
  const score = Math.max(10, Math.min(100, Math.round(55 + conf * 4 - den * 15 - lib * 10)));
  const { votos, ...publicOccurrence } = occ;

  return {
    ...publicOccurrence,
    ...(userId == null ? {} : { minhaAvaliacao: votos?.[String(userId)] || null }),
    validadeRestanteMin: remainingMin,
    confiabilidade: score
  };
}

function updateHistoryForLocation(cidade, endereco, tipoDelta) {
  const cleanName = endereco.split(',')[0].trim();
  let entry = db.history.find(
    (h) => h.cidade === cidade && (h.localNome.toLowerCase().includes(cleanName.toLowerCase()) || cleanName.toLowerCase().includes(h.localNome.toLowerCase()))
  );
  if (!entry) {
    entry = {
      id: (db.history.reduce((m, h) => Math.max(m, h.id), 0) || 0) + 1,
      cidade,
      localNome: cleanName,
      quantidadeTotal: 0,
      quantidadeConfirmadas: 0,
      quantidadeContestadas: 0,
      ultimaOcorrencia: new Date().toISOString(),
      descricao: `Registros colaborativos em ${endereco}`
    };
    db.history.unshift(entry);
  }
  if (tipoDelta === 'total') {
    entry.quantidadeTotal += 1;
    entry.ultimaOcorrencia = new Date().toISOString();
  } else if (tipoDelta === 'confirmada') {
    entry.quantidadeConfirmadas += 1;
  } else if (tipoDelta === 'contestada') {
    entry.quantidadeContestadas += 1;
  }
}

// ============================================================
// API de Clima (Open-Meteo) + Alertas de Chuva
// ============================================================
const weatherCache = {
  fetchedAt: 0,
  data: null
};

function interpretWmoCode(code) {
  if (code === 0) return { label: 'Céu limpo', icon: 'wb_sunny', rainRisk: false };
  if ([1, 2, 3].includes(code)) return { label: 'Parcialmente nublado', icon: 'partly_cloudy_day', rainRisk: false };
  if ([45, 48].includes(code)) return { label: 'Neblina / Visibilidade reduzida', icon: 'foggy', rainRisk: false };
  if ([51, 53, 55, 61].includes(code)) return { label: 'Chuva leve', icon: 'rainy', rainRisk: true };
  if ([63, 65, 80, 81, 82].includes(code)) return { label: 'Chuva moderada a forte', icon: 'thunderstorm', rainRisk: true };
  if ([95, 96, 99].includes(code)) return { label: 'Tempestade com risco de alagamento', icon: 'thunderstorm', rainRisk: true };
  return { label: 'Tempo instável', icon: 'cloud', rainRisk: false };
}

async function getRegionalWeather() {
  const CACHE_MS = 10 * 60 * 1000;
  if (weatherCache.data && Date.now() - weatherCache.fetchedAt < CACHE_MS) {
    return weatherCache.data;
  }

  const cityEntries = Object.entries(CITIES);
  const results = [];

  for (const [cityName, coords] of cityEntries) {
    let cityWeather = null;
    try {
      const url = `https://api.open-meteo.com/v1/forecast?latitude=${coords.lat}&longitude=${coords.lng}&current=temperature_2m,relative_humidity_2m,precipitation,rain,weather_code,wind_speed_10m&hourly=precipitation_probability,precipitation&forecast_days=1&timezone=America%2FSao_Paulo`;
      const controller = new AbortController();
      const timer = setTimeout(() => controller.abort(), 3500);
      const response = await fetch(url, { signal: controller.signal });
      clearTimeout(timer);
      if (response.ok) {
        const json = await response.json();
        const cur = json.current || {};
        const probArr = json.hourly?.precipitation_probability || [];
        const maxProbNextHours = probArr.slice(0, 6).reduce((a, b) => Math.max(a, b || 0), 0);
        const wmo = interpretWmoCode(cur.weather_code ?? 0);
        const precip = Number(cur.precipitation ?? cur.rain ?? 0);
        cityWeather = {
          cidade: cityName,
          temperatura: Math.round(cur.temperature_2m ?? 24),
          umidade: Math.round(cur.relative_humidity_2m ?? 72),
          ventoKmh: Math.round(cur.wind_speed_10m ?? 12),
          precipitacaoMm: precip,
          probabilidadeChuva: maxProbNextHours,
          condicao: wmo.label,
          icone: wmo.icon,
          alertaChuva: precip >= 5 || wmo.rainRisk || maxProbNextHours >= 70,
          fonte: 'Open-Meteo API (Tempo Real)'
        };
      }
    } catch {
      // Fallback offline/sandbox abaixo
    }

    if (!cityWeather) {
      const hasManualRainAlert = db.rainAlerts.some((a) => a.ativo);
      cityWeather = {
        cidade: cityName,
        temperatura: cityName === 'Americana' ? 23 : cityName === 'Sumaré' ? 24 : 22,
        umidade: hasManualRainAlert ? 89 : 68,
        ventoKmh: hasManualRainAlert ? 26 : 14,
        precipitacaoMm: hasManualRainAlert ? 18.4 : 0.4,
        probabilidadeChuva: hasManualRainAlert ? 85 : 30,
        condicao: hasManualRainAlert ? 'Chuva moderada a forte (Monitorado)' : 'Parcialmente nublado',
        icone: hasManualRainAlert ? 'thunderstorm' : 'partly_cloudy_day',
        alertaChuva: hasManualRainAlert,
        fonte: 'Estação Regional SafeRoute (Contingência)'
      };
    }

    results.push(cityWeather);
  }

  weatherCache.fetchedAt = Date.now();
  weatherCache.data = results;
  return results;
}

// ============================================================
// Rotas da API REST
// ============================================================
app.get('/api/status', (req, res) => {
  expireOldOccurrences();
  const activeOccurrences = db.occurrences.filter((o) => o.status === 'ativo' || o.status === 'confirmado');
  res.json({
    project: 'SafeRoute',
    status: 'ONLINE',
    port: PORT,
    regions: Object.keys(CITIES),
    activeOccurrencesCount: activeOccurrences.length,
    chronicSpotsCount: db.chronicSpots.filter((c) => c.ativo).length,
    activeRainAlertsCount: db.rainAlerts.filter((a) => a.ativo).length,
    timestamp: new Date().toISOString()
  });
});

// --- Autenticação (RF01, RF02, RN01) ---
app.post('/api/auth/register', (req, res) => {
  const { nome, email, senha, endereco, cargo, acessibilidadePcd } = req.body || {};
  if (!nome || !email || !senha) {
    return res.status(400).json({ error: 'Nome, e-mail e senha são obrigatórios.' });
  }
  const normalizedEmail = String(email).trim().toLowerCase();
  if (db.users.some((u) => u.email.toLowerCase() === normalizedEmail)) {
    return res.status(409).json({ error: 'Este e-mail já está cadastrado no SafeRoute.' });
  }
  const newUser = {
    id: (db.users.reduce((m, u) => Math.max(m, u.id), 0) || 0) + 1,
    nome: String(nome).trim(),
    email: normalizedEmail,
    senha: hashPassword(String(senha)),
    endereco: endereco ? String(endereco).trim() : 'Americana - SP',
    cargo: cargo === 'motociclista' ? 'motociclista' : 'motorista',
    acessibilidadePcd: Boolean(acessibilidadePcd),
    pontos: 100,
    createdAt: new Date().toISOString()
  };
  db.users.push(newUser);
  saveDb(db);
  const token = signToken(newUser);
  res.status(201).json({ token, user: sanitizeUser(newUser) });
});

app.post('/api/auth/login', (req, res) => {
  const { email, senha } = req.body || {};
  if (!email || !senha) {
    return res.status(400).json({ error: 'Informe e-mail e senha para entrar.' });
  }
  const normalizedEmail = String(email).trim().toLowerCase();
  const user = db.users.find((u) => u.email.toLowerCase() === normalizedEmail);
  if (!user || user.senha !== hashPassword(String(senha))) {
    return res.status(401).json({ error: 'E-mail ou senha inválidos.' });
  }
  const token = signToken(user);
  res.json({ token, user: sanitizeUser(user) });
});

app.post('/api/auth/logout', (req, res) => {
  res.json({ ok: true });
});

app.get('/api/auth/me', requireAuth, (req, res) => {
  res.json({ user: sanitizeUser(req.user) });
});

app.put('/api/auth/preferences', requireAuth, (req, res) => {
  const { acessibilidadePcd, cargo, endereco } = req.body || {};
  if (typeof acessibilidadePcd === 'boolean') req.user.acessibilidadePcd = acessibilidadePcd;
  if (cargo) req.user.cargo = cargo;
  if (endereco) req.user.endereco = endereco;
  saveDb(db);
  res.json({ user: sanitizeUser(req.user) });
});

// --- Clima & Sistema de Alertas de Chuva ---
app.get('/api/weather', async (req, res) => {
  const citiesWeather = await getRegionalWeather();
  const activeRainAlerts = db.rainAlerts.filter((a) => a.ativo);
  const hasHighRainRisk = citiesWeather.some((c) => c.alertaChuva) || activeRainAlerts.length > 0;
  res.json({
    cities: citiesWeather,
    rainAlerts: activeRainAlerts,
    hasHighRainRisk,
    updatedAt: new Date().toISOString()
  });
});

app.get('/api/weather/alerts', (req, res) => {
  res.json(db.rainAlerts);
});

app.post('/api/weather/alerts', (req, res) => {
  const { cidade, nivel, titulo, mensagem, precipitacaoMm } = req.body || {};
  if (!titulo || !mensagem) {
    return res.status(400).json({ error: 'Título e mensagem do alerta são obrigatórios.' });
  }
  const alertItem = {
    id: (db.rainAlerts.reduce((m, a) => Math.max(m, a.id), 0) || 0) + 1,
    cidade: cidade || 'Todas as cidades (Americana, SBO, Nova Odessa, Sumaré)',
    nivel: nivel || 'alerta',
    titulo: String(titulo).trim(),
    mensagem: String(mensagem).trim(),
    precipitacaoMm: Number(precipitacaoMm) || 25,
    ativo: true,
    createdAt: new Date().toISOString()
  };
  db.rainAlerts.unshift(alertItem);
  weatherCache.fetchedAt = 0; // invalida cache de clima
  saveDb(db);
  res.status(201).json(alertItem);
});

app.delete('/api/weather/alerts/:id', (req, res) => {
  const id = parseInt(req.params.id, 10);
  const idx = db.rainAlerts.findIndex((a) => a.id === id);
  if (idx === -1) return res.status(404).json({ error: 'Alerta de chuva não encontrado.' });
  db.rainAlerts.splice(idx, 1);
  weatherCache.fetchedAt = 0;
  saveDb(db);
  res.json({ ok: true });
});

// --- Locais Crônicos de Alagamento (WEB -> Mobile) ---
app.get('/api/chronic-spots', (req, res) => {
  const { cidade, onlyActive } = req.query;
  let list = db.chronicSpots;
  if (cidade && cidade !== 'Todas') {
    list = list.filter((s) => s.cidade === cidade);
  }
  if (onlyActive === 'true') {
    list = list.filter((s) => s.ativo);
  }
  res.json(list);
});

app.post('/api/chronic-spots', (req, res) => {
  const {
    cidade,
    nomeTrecho,
    bairro,
    latitude,
    longitude,
    riscoNivel,
    frequenciaAnual,
    causaPrincipal,
    fonteNoticia,
    linkReferencia,
    raioMetros
  } = req.body || {};

  if (!cidade || !nomeTrecho || latitude === undefined || longitude === undefined) {
    return res.status(400).json({ error: 'Cidade, nome do trecho, latitude e longitude são obrigatórios.' });
  }

  const spot = {
    id: (db.chronicSpots.reduce((m, s) => Math.max(m, s.id), 0) || 0) + 1,
    cidade: String(cidade).trim(),
    nomeTrecho: String(nomeTrecho).trim(),
    bairro: bairro ? String(bairro).trim() : 'Região Monitorada',
    latitude: Number(latitude),
    longitude: Number(longitude),
    riscoNivel: riscoNivel || 'alto',
    frequenciaAnual: Number(frequenciaAnual) || 5,
    causaPrincipal: causaPrincipal ? String(causaPrincipal).trim() : 'Ponto recorrente de acúmulo de água.',
    fonteNoticia: fonteNoticia ? String(fonteNoticia).trim() : 'Cadastro Painel Web / Defesa Civil',
    linkReferencia: linkReferencia ? String(linkReferencia).trim() : '',
    raioMetros: Number(raioMetros) || 120,
    ativo: true,
    createdAt: new Date().toISOString()
  };

  db.chronicSpots.unshift(spot);
  saveDb(db);
  res.status(201).json(spot);
});

app.put('/api/chronic-spots/:id', (req, res) => {
  const id = parseInt(req.params.id, 10);
  const spot = db.chronicSpots.find((s) => s.id === id);
  if (!spot) return res.status(404).json({ error: 'Local crônico não encontrado.' });

  const fields = [
    'cidade', 'nomeTrecho', 'bairro', 'latitude', 'longitude',
    'riscoNivel', 'frequenciaAnual', 'causaPrincipal', 'fonteNoticia',
    'linkReferencia', 'raioMetros', 'ativo'
  ];
  fields.forEach((f) => {
    if (req.body[f] !== undefined) {
      spot[f] = ['latitude', 'longitude', 'frequenciaAnual', 'raioMetros'].includes(f)
        ? Number(req.body[f])
        : req.body[f];
    }
  });
  saveDb(db);
  res.json(spot);
});

app.delete('/api/chronic-spots/:id', (req, res) => {
  const id = parseInt(req.params.id, 10);
  const idx = db.chronicSpots.findIndex((s) => s.id === id);
  if (idx === -1) return res.status(404).json({ error: 'Local crônico não encontrado.' });
  db.chronicSpots.splice(idx, 1);
  saveDb(db);
  res.json({ ok: true });
});

// --- Ocorrências (RF08-RF14, RF18-RF20, RN01-RN06) ---
app.get('/api/occurrences', (req, res) => {
  expireOldOccurrences();
  const { city, type, status, includeExpired } = req.query;
  let items = db.occurrences.slice();

  if (includeExpired !== 'true') {
    items = items.filter((o) => o.status !== 'removido');
  }
  if (city && city !== 'Todas') {
    items = items.filter((o) => o.cidade === city);
  }
  if (type && type !== 'todos') {
    items = items.filter((o) => o.tipo === type);
  }
  if (status && status !== 'todos') {
    items = items.filter((o) => o.status === status);
  }

  items.sort((a, b) => new Date(b.dataOcorrencia) - new Date(a.dataOcorrencia));
  const viewer = getAuthUser(req);
  res.json(items.map((item) => enrichOccurrence(item, viewer?.id)));
});

app.post('/api/occurrences', requireAuth, (req, res) => {
  expireOldOccurrences();
  const {
    tipo,
    gravidade,
    cidade,
    endereco,
    latitude,
    longitude,
    descricao,
    evidenciaUrl,
    validadeHoras
  } = req.body || {};

  // RN02: categoria e localização obrigatórias
  if (!tipo || !cidade || !endereco || latitude === undefined || longitude === undefined) {
    return res.status(400).json({ error: 'Categoria e localização completa (cidade, endereço e coordenadas) são obrigatórias (RN02).' });
  }

  const hours = Math.min(24, Math.max(1, Number(validadeHoras) || (tipo === 'obra' ? 12 : 4)));
  const nowIso = new Date().toISOString();
  const validadeIso = new Date(Date.now() + hours * 3600 * 1000).toISOString();

  const newOcc = {
    id: (db.occurrences.reduce((m, o) => Math.max(m, o.id), 0) || 0) + 1,
    usuarioId: req.user.id,
    reporterName: req.user.nome,
    cidade: String(cidade).trim(),
    endereco: String(endereco).trim(),
    latitude: Number(latitude),
    longitude: Number(longitude),
    tipo: String(tipo).toLowerCase(),
    gravidade: gravidade || 'medio',
    descricao: descricao ? String(descricao).trim() : 'Ocorrência reportada pelo aplicativo SafeRoute.',
    evidenciaUrl: evidenciaUrl || null,
    dataOcorrencia: nowIso,
    validade: validadeIso,
    status: 'ativo',
    confirmacoes: 0,
    liberacoes: 0,
    denuncias: 0,
    votos: {},
    validacoes: [
      {
        autor: req.user.nome,
        tipo: 'registro',
        texto: 'Registrou a ocorrência em tempo real via GPS.',
        tempo: nowIso
      }
    ]
  };

  db.occurrences.unshift(newOcc);
  req.user.pontos = (req.user.pontos || 0) + 25;
  updateHistoryForLocation(newOcc.cidade, newOcc.endereco, 'total');
  saveDb(db);

  res.status(201).json(enrichOccurrence(newOcc, req.user.id));
});

app.post('/api/occurrences/:id/confirm', requireAuth, (req, res) => {
  expireOldOccurrences();
  const id = parseInt(req.params.id, 10);
  const occ = db.occurrences.find((o) => o.id === id);
  if (!occ) return res.status(404).json({ error: 'Ocorrência não encontrada.' });

  const { action, descricao } = req.body || {};
  const nowIso = new Date().toISOString();

  const voteError = registerCommunityVote(occ, req.user.id, action);
  if (voteError) {
    return res.status(voteError.status).json({ error: voteError.message });
  }

  if (action === 'confirmar') {
    occ.confirmacoes = (occ.confirmacoes || 0) + 1;
    // Estende validade em +45 min ao confirmar (RF13 / RN06)
    occ.validade = new Date(Math.max(Date.now(), new Date(occ.validade).getTime()) + 45 * 60000).toISOString();
    if (occ.confirmacoes >= 3 && occ.status === 'ativo') {
      occ.status = 'confirmado';
    }
    occ.validacoes.unshift({
      autor: req.user.nome,
      tipo: 'confirmacao',
      texto: descricao || 'Confirmou que a ocorrência continua ativa no local.',
      tempo: nowIso
    });
    updateHistoryForLocation(occ.cidade, occ.endereco, 'confirmada');
    req.user.pontos = (req.user.pontos || 0) + 10;
  } else if (action === 'liberar') {
    occ.liberacoes = (occ.liberacoes || 0) + 1;
    occ.validacoes.unshift({
      autor: req.user.nome,
      tipo: 'liberacao',
      texto: descricao || 'Informou que a via foi liberada e não há mais bloqueio.',
      tempo: nowIso
    });
    if (occ.liberacoes >= 2 || req.user.cargo === 'admin') {
      occ.status = 'liberado';
    }
    req.user.pontos = (req.user.pontos || 0) + 10;
  } else if (action === 'denunciar') {
    occ.denuncias = (occ.denuncias || 0) + 1;
    occ.validacoes.unshift({
      autor: req.user.nome,
      tipo: 'denuncia',
      texto: descricao || 'Sinalizou relato como incorreto ou desatualizado (RF20).',
      tempo: nowIso
    });
    updateHistoryForLocation(occ.cidade, occ.endereco, 'contestada');
    if (occ.denuncias >= 3) {
      occ.status = 'removido';
    }
  } else if (action === 'atualizar') {
    if (!descricao) return res.status(400).json({ error: 'Informe uma atualização de texto.' });
    occ.validacoes.unshift({
      autor: req.user.nome,
      tipo: 'atualizacao',
      texto: String(descricao).trim(),
      tempo: nowIso
    });
  } else {
    return res.status(400).json({ error: 'Ação inválida. Use confirmar, liberar, denunciar ou atualizar.' });
  }

  saveDb(db);
  res.json(enrichOccurrence(occ, req.user.id));
});

app.patch('/api/occurrences/:id/moderate', (req, res) => {
  const id = parseInt(req.params.id, 10);
  const occ = db.occurrences.find((o) => o.id === id);
  if (!occ) return res.status(404).json({ error: 'Ocorrência não encontrada.' });

  const { status, extendHours } = req.body || {};
  if (status) {
    occ.status = status;
    occ.validacoes.unshift({
      autor: 'Gestor Web / Defesa Civil',
      tipo: 'oficial',
      texto: `Status moderado para: ${status.toUpperCase()}.`,
      tempo: new Date().toISOString()
    });
  }
  if (extendHours) {
    occ.validade = new Date(Date.now() + Number(extendHours) * 3600 * 1000).toISOString();
  }
  saveDb(db);
  res.json(enrichOccurrence(occ));
});

app.delete('/api/occurrences/:id', (req, res) => {
  const id = parseInt(req.params.id, 10);
  const idx = db.occurrences.findIndex((o) => o.id === id);
  if (idx === -1) return res.status(404).json({ error: 'Ocorrência não encontrada.' });
  db.occurrences.splice(idx, 1);
  saveDb(db);
  res.json({ ok: true });
});

// --- Histórico de Ocorrências (RF19) ---
app.get('/api/history', (req, res) => {
  const { cidade } = req.query;
  let list = db.history;
  if (cidade && cidade !== 'Todas') {
    list = list.filter((h) => h.cidade === cidade);
  }
  res.json(list);
});

// --- Pesquisa de Locais e Endereços (RF04) ---
app.get('/api/places/search', async (req, res) => {
  const q = String(req.query.q || '').trim();
  if (!q) return res.json(REGIONAL_PLACES.slice(0, 8));

  const lower = q.toLowerCase();
  const localMatches = REGIONAL_PLACES.filter(
    (p) =>
      p.name.toLowerCase().includes(lower) ||
      p.neighborhood.toLowerCase().includes(lower) ||
      p.city.toLowerCase().includes(lower)
  );

  // Combina também com locais crônicos cadastrados no Web
  const chronicMatches = db.chronicSpots
    .filter((s) => s.nomeTrecho.toLowerCase().includes(lower) || s.cidade.toLowerCase().includes(lower) || (s.bairro || '').toLowerCase().includes(lower))
    .map((s) => ({
      id: `c-${s.id}`,
      name: s.nomeTrecho,
      neighborhood: s.bairro || 'Ponto Monitorado',
      city: s.cidade,
      lat: s.latitude,
      lng: s.longitude
    }));

  const combined = [...localMatches, ...chronicMatches].slice(0, 8);
  if (combined.length >= 3 || q.length < 3) {
    return res.json(combined);
  }

  // Fallback opcional Nominatim para endereços novos na região
  try {
    const viewbox = '-47.48,-22.68,-47.20,-22.88';
    const url = `https://nominatim.openstreetmap.org/search?format=json&limit=5&countrycodes=br&viewbox=${viewbox}&bounded=1&q=${encodeURIComponent(q)}`;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 3000);
    const resp = await fetch(url, {
      headers: { 'User-Agent': 'SafeRoute-Academic-App/1.0' },
      signal: controller.signal
    });
    clearTimeout(timer);
    if (resp.ok) {
      const data = await resp.json();
      const osmResults = data.map((item, idx) => ({
        id: `osm-${idx}`,
        name: item.display_name.split(',').slice(0, 2).join(', '),
        neighborhood: item.display_name.split(',')[2] || 'Região RPT',
        city: item.display_name.includes('Sumaré') ? 'Sumaré' : item.display_name.includes('Nova Odessa') ? 'Nova Odessa' : item.display_name.includes('Santa Bárbara') ? "Santa Bárbara d'Oeste" : 'Americana',
        lat: Number(item.lat),
        lng: Number(item.lon)
      }));
      return res.json([...combined, ...osmResults].slice(0, 8));
    }
  } catch {
    // Sem rede -> retorna locais regionais
  }

  res.json(combined);
});

// --- Motor de Rotas Seguras e Camadas (RF05, RF06, RF16, RF17, RN03, RN07, RN08, PCD) ---
async function fetchOsrmRoutes(coordsList, profile = 'driving') {
  const coordStr = coordsList.map((c) => `${c.lng},${c.lat}`).join(';');
  const url = `https://router.project-osrm.org/route/v1/${profile}/${coordStr}?alternatives=true&overview=full&geometries=geojson&steps=true`;
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 4500);
  const resp = await fetch(url, { signal: controller.signal });
  clearTimeout(timer);
  if (!resp.ok) throw new Error('OSRM indisponível');
  const json = await resp.json();
  if (!json.routes || json.routes.length === 0) throw new Error('Nenhuma rota OSRM');
  return json.routes;
}

function buildFallbackRouteGeometry(origin, dest, offsetLat = 0, offsetLng = 0) {
  const mid1 = [
    origin.lat + (dest.lat - origin.lat) * 0.35 + offsetLat,
    origin.lng + (dest.lng - origin.lng) * 0.35 + offsetLng
  ];
  const mid2 = [
    origin.lat + (dest.lat - origin.lat) * 0.7 + offsetLat * 0.8,
    origin.lng + (dest.lng - origin.lng) * 0.7 + offsetLng * 0.8
  ];
  return [
    [origin.lat, origin.lng],
    mid1,
    mid2,
    [dest.lat, dest.lng]
  ];
}

function evaluateRouteHazards(polylineCoords, activeOccs, chronicSpots, mode, hasRain) {
  const detectedHazards = [];
  const thresholdMeters = mode === 'pcd' ? 110 : 80; // RN03 (>= 50m) e margem extra para PCD

  activeOccs.forEach((occ) => {
    const dist = minDistanceToPolylineMeters(occ.latitude, occ.longitude, polylineCoords);
    if (dist <= thresholdMeters) {
      const isBlocking =
        occ.tipo === 'alagamento' ||
        occ.tipo === 'enchente' ||
        occ.tipo === 'interdicao' ||
        occ.gravidade === 'grave' ||
        (mode === 'pcd' && occ.tipo === 'obra');
      detectedHazards.push({
        source: 'occurrence',
        id: occ.id,
        tipo: occ.tipo,
        gravidade: occ.gravidade,
        titulo: occ.endereco,
        cidade: occ.cidade,
        distanceMeters: Math.round(dist),
        blocking: isBlocking
      });
    }
  });

  chronicSpots.forEach((spot) => {
    if (!spot.ativo) return;
    const dist = minDistanceToPolylineMeters(spot.latitude, spot.longitude, polylineCoords);
    if (dist <= (spot.raioMetros || 120)) {
      detectedHazards.push({
        source: 'chronic',
        id: spot.id,
        tipo: 'ponto_cronico',
        gravidade: spot.riscoNivel,
        titulo: spot.nomeTrecho,
        cidade: spot.cidade,
        distanceMeters: Math.round(dist),
        blocking: hasRain && spot.riscoNivel === 'critico'
      });
    }
  });

  return detectedHazards;
}

app.post('/api/routes/calculate', async (req, res) => {
  expireOldOccurrences();
  const { origin, destination, mode = 'carro' } = req.body || {};

  if (!origin || !destination || origin.lat === undefined || destination.lat === undefined) {
    return res.status(400).json({ error: 'Origem e destino com coordenadas são obrigatórios.' });
  }

  const activeOccs = db.occurrences.filter((o) => o.status === 'ativo' || o.status === 'confirmado');
  const weatherList = await getRegionalWeather();
  const hasRain = weatherList.some((w) => w.alertaChuva) || db.rainAlerts.some((a) => a.ativo);

  const osrmProfile = mode === 'pe' || mode === 'pcd' ? 'foot' : 'driving';
  const speedMultiplier = mode === 'moto' ? 0.85 : mode === 'pcd' ? 1.35 : mode === 'pe' ? 1.1 : 1.0;

  let candidateRoutes = [];

  try {
    const osrmRoutes = await fetchOsrmRoutes([origin, destination], osrmProfile);
    candidateRoutes = osrmRoutes.map((r, index) => {
      const coords = r.geometry.coordinates.map(([lng, lat]) => [lat, lng]);
      const steps = (r.legs?.[0]?.steps || []).map((s) => ({
        instruction: s.maneuver?.type ? `${s.maneuver.type} ${s.name ? 'em ' + s.name : ''}`.trim() : 'Siga em frente',
        distanceMeters: Math.round(s.distance || 0),
        name: s.name || ''
      }));
      return {
        id: `route-osrm-${index + 1}`,
        coords,
        distanceKm: Number((r.distance / 1000).toFixed(2)),
        durationMin: Math.max(2, Math.round((r.duration / 60) * speedMultiplier)),
        steps,
        viaLabel: r.legs?.[0]?.summary || (index === 0 ? 'Via Principal' : 'Via Alternativa')
      };
    });
  } catch {
    const directDistKm = Number(((haversineMeters(origin.lat, origin.lng, destination.lat, destination.lng) / 1000) * 1.25).toFixed(2));
    const baseMin = Math.max(4, Math.round((directDistKm / (mode === 'pe' || mode === 'pcd' ? 4.5 : 34)) * 60 * speedMultiplier));
    candidateRoutes = [
      {
        id: 'route-direct-1',
        coords: buildFallbackRouteGeometry(origin, destination, 0, 0),
        distanceKm: directDistKm,
        durationMin: baseMin,
        steps: [
          { instruction: `Sair de ${origin.label || 'Origem atual'}`, distanceMeters: Math.round(directDistKm * 300), name: origin.label || '' },
          { instruction: 'Seguir pelo corredor viário principal', distanceMeters: Math.round(directDistKm * 500), name: 'Corredor Principal' },
          { instruction: `Chegada em ${destination.label || 'Destino'}`, distanceMeters: Math.round(directDistKm * 200), name: destination.label || '' }
        ],
        viaLabel: 'Trajeto Direto'
      },
      {
        id: 'route-alt-2',
        coords: buildFallbackRouteGeometry(origin, destination, 0.009, -0.008),
        distanceKm: Number((directDistKm * 1.18).toFixed(2)),
        durationMin: Math.round(baseMin * 1.15),
        steps: [
          { instruction: `Sair de ${origin.label || 'Origem atual'} sentido via alta`, distanceMeters: Math.round(directDistKm * 350), name: 'Desvio Alto' },
          { instruction: 'Contornar bacia e áreas de baixada', distanceMeters: Math.round(directDistKm * 550), name: 'Anel Alternativo' },
          { instruction: `Chegada segura em ${destination.label || 'Destino'}`, distanceMeters: Math.round(directDistKm * 280), name: destination.label || '' }
        ],
        viaLabel: 'Desvio Preventivo Norte'
      }
    ];
  }

  // Avaliar riscos em cada rota
  let evaluated = candidateRoutes.map((r) => {
    const hazards = evaluateRouteHazards(r.coords, activeOccs, db.chronicSpots, mode, hasRain);
    const blockingCount = hazards.filter((h) => h.blocking).length;
    return { ...r, hazards, blockingCount };
  });

  // Se a rota principal tiver bloqueio e nenhuma alternativa estiver 100% livre, tenta gerar desvio explícito via waypoint
  const hasFreeRoute = evaluated.some((r) => r.blockingCount === 0);
  if (!hasFreeRoute && evaluated.length > 0) {
    const firstHazard = evaluated[0].hazards.find((h) => h.blocking) || evaluated[0].hazards[0];
    const midLat = (origin.lat + destination.lat) / 2;
    const midLng = (origin.lng + destination.lng) / 2;
    const detourOffsets = [
      [0.014, 0.012],
      [-0.014, -0.012],
      [0.015, -0.013]
    ];

    for (const [dLat, dLng] of detourOffsets) {
      const wp = { lat: midLat + dLat, lng: midLng + dLng };
      let detourCandidate = null;
      try {
        const osrmDetour = await fetchOsrmRoutes([origin, wp, destination], osrmProfile);
        if (osrmDetour[0]) {
          const coords = osrmDetour[0].geometry.coordinates.map(([lng, lat]) => [lat, lng]);
          detourCandidate = {
            id: `route-detour-${Date.now()}`,
            coords,
            distanceKm: Number((osrmDetour[0].distance / 1000).toFixed(2)),
            durationMin: Math.max(3, Math.round((osrmDetour[0].duration / 60) * speedMultiplier)),
            steps: (osrmDetour[0].legs || []).flatMap((leg) =>
              (leg.steps || []).map((s) => ({
                instruction: s.maneuver?.type ? `${s.maneuver.type} ${s.name ? 'em ' + s.name : ''}`.trim() : 'Seguir pelo desvio seguro',
                distanceMeters: Math.round(s.distance || 0),
                name: s.name || ''
              }))
            ),
            viaLabel: `Desvio Seguro (evitando ${firstHazard ? firstHazard.titulo.split('(')[0].trim() : 'alagamento'})`
          };
        }
      } catch {
        const distKm = Number((evaluated[0].distanceKm * 1.24).toFixed(2));
        detourCandidate = {
          id: `route-detour-fb-${dLat}`,
          coords: buildFallbackRouteGeometry(origin, destination, dLat, dLng),
          distanceKm: distKm,
          durationMin: Math.round(evaluated[0].durationMin * 1.2),
          steps: [
            { instruction: 'Pegar via de desvio elevada', distanceMeters: Math.round(distKm * 450), name: 'Desvio Seguro' },
            { instruction: `Contornar trecho comprometido (${firstHazard?.titulo || 'risco'})`, distanceMeters: Math.round(distKm * 450), name: 'Via Alternativa' },
            { instruction: `Chegada em ${destination.label || 'Destino'}`, distanceMeters: Math.round(distKm * 340), name: destination.label || '' }
          ],
          viaLabel: `Desvio Seguro (evitando ${firstHazard ? firstHazard.titulo.split('(')[0].trim() : 'trecho crítico'})`
        };
      }

      if (detourCandidate) {
        const hazards = evaluateRouteHazards(detourCandidate.coords, activeOccs, db.chronicSpots, mode, hasRain);
        const blockingCount = hazards.filter((h) => h.blocking).length;
        evaluated.push({ ...detourCandidate, hazards, blockingCount });
        if (blockingCount === 0) break;
      }
    }
  }

  // Ordenar: rotas livres de bloqueio primeiro, depois menor tempo
  evaluated.sort((a, b) => {
    if (a.blockingCount !== b.blockingCount) return a.blockingCount - b.blockingCount;
    return a.durationMin - b.durationMin;
  });

  // Formatar resposta clara para a UI
  const routesFormatted = evaluated.slice(0, 3).map((r, idx) => {
    const isSafe = r.blockingCount === 0;
    return {
      ...r,
      recommended: idx === 0 && isSafe,
      statusBadge: isSafe
        ? '100% Livre de Alagamentos'
        : r.hazards.some((h) => h.tipo === 'alagamento' || h.tipo === 'enchente')
          ? 'Atenção: Risco de Alagamento no Trecho'
          : 'Atenção: Obra / Interdição Próxima',
      riskLevel: isSafe ? (r.hazards.length > 0 ? 'atencao' : 'segura') : 'bloqueada',
      pcdFriendly: mode === 'pcd' && isSafe
    };
  });

  const safeRouteWarning = !routesFormatted.some((r) => r.blockingCount === 0);

  // Salvar rota no histórico (RF05 / DER ROTA)
  const topRoute = routesFormatted[0];
  const authUser = getAuthUser(req);
  if (topRoute) {
    db.routes.unshift({
      id: (db.routes.reduce((m, rt) => Math.max(m, rt.id), 0) || 0) + 1,
      usuarioId: authUser ? authUser.id : null,
      origem: origin.label || 'Localização Atual',
      destino: destination.label || 'Destino',
      modo: mode,
      distanciaKm: topRoute.distanceKm,
      tempoEstimadoMin: topRoute.durationMin,
      desvioAplicado: topRoute.viaLabel.includes('Desvio'),
      status: 'calculada',
      createdAt: new Date().toISOString()
    });
    if (db.routes.length > 50) db.routes.length = 50;
    saveDb(db);
  }

  res.json({
    origin,
    destination,
    mode,
    hasRain,
    safeRouteWarning, // RN08
    warningMessage: safeRouteWarning
      ? 'Não foi identificada uma rota alternativa totalmente livre de pontos críticos. Redobre a atenção ou aguarde a liberação da via.'
      : null,
    routes: routesFormatted
  });
});

app.get('/api/routes', (req, res) => {
  res.json(db.routes.slice(0, 20));
});

app.listen(PORT, () => {
  console.log('====================================================');
  console.log('  SafeRoute - Servidor Completo em Execução');
  console.log(`  App Mobile:  http://localhost:${PORT}`);
  console.log(`  Painel Web:  http://localhost:${PORT}/admin.html`);
  console.log('====================================================');
});
