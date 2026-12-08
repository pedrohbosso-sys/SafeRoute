const crypto = require('crypto');

function hashPassword(password) {
  const salt = 'saferoute_salt_v1';
  return crypto.scryptSync(password, salt, 32).toString('hex');
}

const now = Date.now();
const min = (m) => new Date(now - m * 60 * 1000).toISOString();
const plusHours = (h) => new Date(now + h * 60 * 60 * 1000).toISOString();

const CITIES = {
  'Americana': { lat: -22.7391, lng: -47.3314, label: 'Americana - SP' },
  "Santa Bárbara d'Oeste": { lat: -22.7539, lng: -47.4147, label: "Santa Bárbara d'Oeste - SP" },
  'Nova Odessa': { lat: -22.7794, lng: -47.2952, label: 'Nova Odessa - SP' },
  'Sumaré': { lat: -22.8219, lng: -47.2669, label: 'Sumaré - SP' }
};

const REGIONAL_PLACES = [
  { id: 'p1', name: 'Av. Bandeirantes, 1200', neighborhood: 'Centro / Vila Medon', city: 'Americana', lat: -22.7426, lng: -47.3264 },
  { id: 'p2', name: 'Rua Carioba, 450', neighborhood: 'Carioba', city: 'Americana', lat: -22.7358, lng: -47.3422 },
  { id: 'p3', name: 'Rua Bahia, 310', neighborhood: 'Vila Frezzarin', city: 'Americana', lat: -22.7458, lng: -47.3289 },
  { id: 'p4', name: 'Rua Diogo de Faria, 180', neighborhood: 'Centro', city: 'Americana', lat: -22.7385, lng: -47.3335 },
  { id: 'p5', name: 'Av. Paschoal Ardito, 800', neighborhood: 'São Vito', city: 'Americana', lat: -22.7248, lng: -47.3210 },
  { id: 'p6', name: 'Terminal Urbano de Americana', neighborhood: 'Centro', city: 'Americana', lat: -22.7398, lng: -47.3309 },
  { id: 'p7', name: 'Ponte Roldão Jorge Ferreira', neighborhood: 'San Marino / Jd. Laranjeiras', city: "Santa Bárbara d'Oeste", lat: -22.7554, lng: -47.4195 },
  { id: 'p8', name: 'Jardim Conceição (Av. Monte Castelo)', neighborhood: 'Jardim Conceição', city: "Santa Bárbara d'Oeste", lat: -22.7590, lng: -47.4105 },
  { id: 'p9', name: 'Vila Sartori', neighborhood: 'Vila Sartori', city: "Santa Bárbara d'Oeste", lat: -22.7510, lng: -47.4070 },
  { id: 'p10', name: 'Tivoli Shopping', neighborhood: 'Vila Mollon IV', city: "Santa Bárbara d'Oeste", lat: -22.7465, lng: -47.3728 },
  { id: 'p11', name: 'Av. Ampélio Gazzetta (Pescoço da Égua)', neighborhood: 'Córrego Capuava', city: 'Nova Odessa', lat: -22.7855, lng: -47.2950 },
  { id: 'p12', name: 'Jardim São Jorge / Ribeirão Quilombo', neighborhood: 'Jardim São Jorge', city: 'Nova Odessa', lat: -22.7790, lng: -47.2912 },
  { id: 'p13', name: 'Estação Ferroviária de Nova Odessa', neighborhood: 'Centro', city: 'Nova Odessa', lat: -22.7779, lng: -47.2968 },
  { id: 'p14', name: 'Vila Diva (Ribeirão Quilombo)', neighborhood: 'Vila Diva', city: 'Sumaré', lat: -22.8225, lng: -47.2740 },
  { id: 'p15', name: 'Rua Crenac / Três Pontes', neighborhood: 'Três Pontes', city: 'Sumaré', lat: -22.8152, lng: -47.2695 },
  { id: 'p16', name: 'Jardim Primavera / São Domingos', neighborhood: 'Jardim Primavera', city: 'Sumaré', lat: -22.8280, lng: -47.2610 },
  { id: 'p17', name: 'Av. Rebouças, 2400', neighborhood: 'Centro', city: 'Sumaré', lat: -22.8211, lng: -47.2667 }
];

function createInitialDb() {
  return {
    users: [
      {
        id: 1,
        nome: 'Carlos Silva',
        email: 'motorista@saferoute.com.br',
        senha: hashPassword('123456'),
        endereco: 'Centro, Americana - SP',
        cargo: 'motorista',
        acessibilidadePcd: false,
        pontos: 1420,
        createdAt: min(1440 * 30)
      },
      {
        id: 2,
        nome: 'Gestor Defesa Civil',
        email: 'admin@saferoute.com.br',
        senha: hashPassword('admin123'),
        endereco: 'Paço Municipal, Americana - SP',
        cargo: 'admin',
        acessibilidadePcd: false,
        pontos: 5000,
        createdAt: min(1440 * 60)
      },
      {
        id: 3,
        nome: 'Mariana Siqueira',
        email: 'mariana@saferoute.com.br',
        senha: hashPassword('123456'),
        endereco: "Vila Sartori, Santa Bárbara d'Oeste - SP",
        cargo: 'motorista',
        acessibilidadePcd: true,
        pontos: 1980,
        createdAt: min(1440 * 20)
      }
    ],
    chronicSpots: [
      {
        id: 1,
        cidade: 'Americana',
        nomeTrecho: 'Avenida Bandeirantes (Ribeirão Quilombo)',
        bairro: 'Centro / Vila Medon',
        latitude: -22.7426,
        longitude: -47.3264,
        riscoNivel: 'critico',
        frequenciaAnual: 14,
        causaPrincipal: 'Transbordamento do Ribeirão Quilombo após chuvas acima de 40mm; interdição parcial frequente.',
        fonteNoticia: 'Prefeitura de Americana — Notícia #37076 & Plano de Drenagem (Lei 6049)',
        linkReferencia: 'https://www.americana.sp.gov.br/americana-index.php?a=noticia&id=37076',
        raioMetros: 150,
        ativo: true,
        createdAt: min(1440 * 15)
      },
      {
        id: 2,
        cidade: 'Americana',
        nomeTrecho: 'Rua Bahia & Rua Carioba',
        bairro: 'Vila Frezzarin / Carioba',
        latitude: -22.7458,
        longitude: -47.3289,
        riscoNivel: 'alto',
        frequenciaAnual: 11,
        causaPrincipal: 'Acúmulo rápido de água pluvial e refluxo de drenagem em dias de chuva intensa.',
        fonteNoticia: 'Prefeitura de Americana — Monitoramento Ribeirão Quilombo (#37074)',
        linkReferencia: 'https://www.americana.sp.gov.br/americana-index.php?a=noticia&id=37074',
        raioMetros: 120,
        ativo: true,
        createdAt: min(1440 * 14)
      },
      {
        id: 3,
        cidade: "Santa Bárbara d'Oeste",
        nomeTrecho: 'Ponte Roldão Jorge Ferreira',
        bairro: 'San Marino / Jardim das Laranjeiras',
        latitude: -22.7554,
        longitude: -47.4195,
        riscoNivel: 'critico',
        frequenciaAnual: 9,
        causaPrincipal: 'Alagamentos severos e danos estruturais em enxurradas (Decreto Municipal nº 7.808/2026).',
        fonteNoticia: 'Prefeitura de SBO — Situação de Emergência (#73913)',
        linkReferencia: 'https://www.santabarbara.sp.gov.br/portal/noticias/0/3/73913/prefeitura-de-santa-barbara-doeste-decreta-situacao-de-emergencia-apos-chuvas-intensas/',
        raioMetros: 140,
        ativo: true,
        createdAt: min(1440 * 12)
      },
      {
        id: 4,
        cidade: "Santa Bárbara d'Oeste",
        nomeTrecho: 'Jardim Conceição & Vila Sartori',
        bairro: 'Jardim Conceição',
        latitude: -22.7590,
        longitude: -47.4105,
        riscoNivel: 'alto',
        frequenciaAnual: 8,
        causaPrincipal: 'Baixada com histórico de alagamentos e dificuldade de escoamento em temporais.',
        fonteNoticia: 'Levantamento Regional SafeRoute / Defesa Civil SBO',
        linkReferencia: 'https://www.santabarbara.sp.gov.br/portal/leis_decretos/20161',
        raioMetros: 130,
        ativo: true,
        createdAt: min(1440 * 11)
      },
      {
        id: 5,
        cidade: 'Nova Odessa',
        nomeTrecho: 'Av. Ampélio Gazzetta (Pescoço da Égua)',
        bairro: 'Córrego Capuava',
        latitude: -22.7855,
        longitude: -47.2950,
        riscoNivel: 'critico',
        frequenciaAnual: 12,
        causaPrincipal: 'Histórico de alagamentos, erosão e obras de travessia no Córrego Capuava com interdição viária.',
        fonteNoticia: 'Prefeitura de Nova Odessa — Obras e Interdição Total',
        linkReferencia: 'https://novaodessa.sp.gov.br/noticias/destaques/comecam-as-obras-para-a-nova-travessia-do-corrego-capauva-em-nova-odessa',
        raioMetros: 150,
        ativo: true,
        createdAt: min(1440 * 10)
      },
      {
        id: 6,
        cidade: 'Nova Odessa',
        nomeTrecho: 'Jardim São Jorge / Ribeirão Quilombo',
        bairro: 'Jardim São Jorge',
        latitude: -22.7790,
        longitude: -47.2912,
        riscoNivel: 'alto',
        frequenciaAnual: 7,
        causaPrincipal: 'Área monitorada pela Defesa Civil com passagens inferiores sujeitas a inundação.',
        fonteNoticia: 'Prefeitura de Nova Odessa — Força-tarefa e Monitoramento',
        linkReferencia: 'https://novaodessa.sp.gov.br/noticias/destaques/forca-tarefa-em-nova-odessa-trabalha-na-limpeza-das-ruas-atingidas-pelas-chuvas-1',
        raioMetros: 120,
        ativo: true,
        createdAt: min(1440 * 9)
      },
      {
        id: 7,
        cidade: 'Sumaré',
        nomeTrecho: 'Vila Diva & Rua Crenac (Ribeirão Quilombo)',
        bairro: 'Vila Diva / Três Pontes',
        latitude: -22.8225,
        longitude: -47.2740,
        riscoNivel: 'critico',
        frequenciaAnual: 13,
        causaPrincipal: 'Enchentes recorrentes às margens do Ribeirão Quilombo afetando vias e residências.',
        fonteNoticia: 'Prefeitura de Sumaré — Regiões atingidas por alagamentos & Plano Diretor',
        linkReferencia: 'https://www.sumare.sp.gov.br/cidadao/noticia/sumare-reforca-prevencao-a-leptospirose-nas-regioes-atingidas-por-alagamentos',
        raioMetros: 160,
        ativo: true,
        createdAt: min(1440 * 8)
      }
    ],
    occurrences: [
      {
        id: 1,
        usuarioId: 1,
        reporterName: 'Carlos S. (Motorista)',
        cidade: 'Americana',
        endereco: 'Av. Bandeirantes, 1200 (próx. Ribeirão Quilombo)',
        latitude: -22.7426,
        longitude: -47.3264,
        tipo: 'alagamento',
        gravidade: 'grave',
        descricao: 'Água subindo rápido cobrindo meio-fio e duas faixas. Carros baixos não passam com segurança.',
        evidenciaUrl: null,
        dataOcorrencia: min(12),
        validade: plusHours(4),
        status: 'confirmado',
        confirmacoes: 18,
        liberacoes: 1,
        denuncias: 0,
        validacoes: [
          { autor: 'Defesa Civil de Americana', tipo: 'oficial', texto: 'Confirmou ponto de alagamento intransitável.', tempo: min(8) },
          { autor: '3 motoristas', tipo: 'confirmacao', texto: 'Confirmaram trânsito bloqueado pelo aplicativo.', tempo: min(5) }
        ]
      },
      {
        id: 2,
        usuarioId: 3,
        reporterName: 'Mariana Siqueira',
        cidade: "Santa Bárbara d'Oeste",
        endereco: 'Ponte Roldão Jorge Ferreira (San Marino)',
        latitude: -22.7554,
        longitude: -47.4195,
        tipo: 'enchente',
        gravidade: 'medio',
        descricao: 'Nível do córrego elevado com lâmina de água de 25cm na cabeceira da ponte. Desvio recomendado.',
        evidenciaUrl: null,
        dataOcorrencia: min(26),
        validade: plusHours(3),
        status: 'confirmado',
        confirmacoes: 9,
        liberacoes: 0,
        denuncias: 0,
        validacoes: [
          { autor: 'João P. (Motociclista)', tipo: 'confirmacao', texto: 'Correnteza forte na pista direita.', tempo: min(14) }
        ]
      },
      {
        id: 3,
        usuarioId: 2,
        reporterName: 'Defesa Civil Nova Odessa',
        cidade: 'Nova Odessa',
        endereco: 'Av. Ampélio Gazzetta (Pescoço da Égua)',
        latitude: -22.7855,
        longitude: -47.2950,
        tipo: 'obra',
        gravidade: 'grave',
        descricao: 'Interdição total para obras de nova travessia do Córrego Capuava. Utilize desvio sinalizado.',
        evidenciaUrl: null,
        dataOcorrencia: min(55),
        validade: plusHours(12),
        status: 'confirmado',
        confirmacoes: 24,
        liberacoes: 0,
        denuncias: 0,
        validacoes: [
          { autor: 'Defesa Civil de Nova Odessa', tipo: 'oficial', texto: 'Via sinalizada e bloqueada.', tempo: min(40) }
        ]
      },
      {
        id: 4,
        usuarioId: 1,
        reporterName: 'Ana Souza',
        cidade: 'Sumaré',
        endereco: 'Vila Diva — Rua Crenac (próx. Ribeirão Quilombo)',
        latitude: -22.8225,
        longitude: -47.2740,
        tipo: 'alagamento',
        gravidade: 'lamina',
        descricao: 'Lâmina d’água acumulada (~10cm) após pancada de chuva. Transitável com cautela.',
        evidenciaUrl: null,
        dataOcorrencia: min(19),
        validade: plusHours(2),
        status: 'ativo',
        confirmacoes: 4,
        liberacoes: 1,
        denuncias: 0,
        validacoes: [
          { autor: 'Marcos Lima', tipo: 'confirmacao', texto: 'Bueiro entupido na esquina.', tempo: min(11) }
        ]
      },
      {
        id: 5,
        usuarioId: 3,
        reporterName: 'Lucas Andrade',
        cidade: 'Americana',
        endereco: 'Rua Carioba, 450',
        latitude: -22.7358,
        longitude: -47.3422,
        tipo: 'interdicao',
        gravidade: 'medio',
        descricao: 'Queda de galho bloqueando faixa da esquerda após rajada de vento e chuva.',
        evidenciaUrl: null,
        dataOcorrencia: min(35),
        validade: plusHours(3),
        status: 'ativo',
        confirmacoes: 6,
        liberacoes: 2,
        denuncias: 0,
        validacoes: []
      }
    ],
    rainAlerts: [
      {
        id: 1,
        cidade: 'Região Metropolitana (Americana, SBO, Nova Odessa e Sumaré)',
        nivel: 'alerta',
        titulo: 'Alerta de Sistema de Chuvas • CEMADEN / Defesa Civil',
        mensagem: 'Núcleo de chuva moderada a forte atuando sobre a bacia do Ribeirão Quilombo. Evite baixadas e pontes.',
        precipitacaoMm: 32,
        ativo: true,
        createdAt: min(18)
      }
    ],
    routes: [],
    alerts: [],
    history: [
      { id: 1, cidade: 'Americana', localNome: 'Av. Bandeirantes (Ribeirão Quilombo)', quantidadeTotal: 38, quantidadeConfirmadas: 33, quantidadeContestadas: 2, ultimaOcorrencia: min(12), descricao: 'Principal corredor com histórico de transbordamento.' },
      { id: 2, cidade: 'Americana', localNome: 'Rua Bahia & Rua Carioba', quantidadeTotal: 21, quantidadeConfirmadas: 18, quantidadeContestadas: 1, ultimaOcorrencia: min(35), descricao: 'Acúmulo pluvial recorrente.' },
      { id: 3, cidade: "Santa Bárbara d'Oeste", localNome: 'Ponte Roldão Jorge Ferreira', quantidadeTotal: 19, quantidadeConfirmadas: 17, quantidadeContestadas: 0, ultimaOcorrencia: min(26), descricao: 'Risco geo-hidrológico após chuvas intensas.' },
      { id: 4, cidade: 'Nova Odessa', localNome: 'Av. Ampélio Gazzetta (Pescoço da Égua)', quantidadeTotal: 29, quantidadeConfirmadas: 27, quantidadeContestadas: 1, ultimaOcorrencia: min(55), descricao: 'Obra e travessia crítica no Córrego Capuava.' },
      { id: 5, cidade: 'Sumaré', localNome: 'Vila Diva & Rua Crenac', quantidadeTotal: 25, quantidadeConfirmadas: 21, quantidadeContestadas: 2, ultimaOcorrencia: min(19), descricao: 'Margem do Ribeirão Quilombo.' }
    ]
  };
}

module.exports = {
  CITIES,
  REGIONAL_PLACES,
  hashPassword,
  createInitialDb
};
