-- ============================================================
-- SCHEMA DDL - SafeRoute (Navegação Inteligente e Colaborativa)
-- Banco de Dados: PostgreSQL com extensão PostGIS (via Supabase)
-- Baseado integralmente no DER do docSafeRoutes
-- ============================================================

CREATE EXTENSION IF NOT EXISTS postgis;

-- 1. USUARIO
CREATE TABLE IF NOT EXISTS usuario (
    id SERIAL PRIMARY KEY,
    nome VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    senha VARCHAR(255) NOT NULL,
    endereco VARCHAR(255),
    cargo VARCHAR(50) DEFAULT 'motorista', -- 'motorista', 'motociclista', 'admin', 'defesa_civil'
    acessibilidade_pcd BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 2. LOCAL
CREATE TABLE IF NOT EXISTS local (
    id SERIAL PRIMARY KEY,
    cidade VARCHAR(120) NOT NULL, -- Americana, Santa Bárbara d'Oeste, Nova Odessa, Sumaré
    endereco VARCHAR(255) NOT NULL,
    latitude DECIMAL(10, 8) NOT NULL,
    longitude DECIMAL(11, 8) NOT NULL,
    geom GEOGRAPHY(Point, 4326),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 3. LOCAIS_CRONICOS (Cadastrados via Painel Web com base em dados reais e notícias)
CREATE TABLE IF NOT EXISTS locais_cronicos (
    id SERIAL PRIMARY KEY,
    local_id INT REFERENCES local(id) ON DELETE CASCADE,
    cidade VARCHAR(120) NOT NULL,
    nome_trecho VARCHAR(255) NOT NULL,
    bairro_regiao VARCHAR(150),
    risco_nivel VARCHAR(40) DEFAULT 'alto', -- 'critico', 'alto', 'moderado'
    frequencia_anual INT DEFAULT 5,
    causa_principal TEXT,
    fonte_noticia TEXT,
    link_referencia TEXT,
    raio_risco_metros INT DEFAULT 120,
    ativo BOOLEAN DEFAULT TRUE,
    cadastrado_por INT REFERENCES usuario(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 4. OCORRENCIA
CREATE TABLE IF NOT EXISTS ocorrencia (
    id SERIAL PRIMARY KEY,
    usuario_id INT REFERENCES usuario(id) ON DELETE CASCADE,
    local_id INT REFERENCES local(id) ON DELETE CASCADE,
    tipo VARCHAR(60) NOT NULL, -- 'alagamento', 'enchente', 'obra', 'interdicao', 'outro'
    gravidade VARCHAR(60) DEFAULT 'medio', -- 'lamina', 'medio', 'grave'
    descricao TEXT,
    evidencia_url TEXT,
    data_ocorrencia TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    validade TIMESTAMP WITH TIME ZONE NOT NULL, -- Expiração automática (RF18 / RN05)
    status VARCHAR(40) DEFAULT 'ativo', -- 'ativo', 'confirmado', 'liberado', 'expirado', 'removido'
    denuncias_count INT DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 5. CONFIRMACAO
CREATE TABLE IF NOT EXISTS confirmacao (
    id SERIAL PRIMARY KEY,
    ocorrencia_id INT NOT NULL REFERENCES ocorrencia(id) ON DELETE CASCADE,
    usuario_id INT NOT NULL REFERENCES usuario(id) ON DELETE CASCADE,
    confirmada BOOLEAN NOT NULL, -- TRUE = confirma ativa, FALSE = via liberada / contestada
    tipo_acao VARCHAR(40) DEFAULT 'confirmacao', -- 'confirmacao', 'liberacao', 'denuncia', 'atualizacao'
    descricao TEXT,
    data_confirmacao TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (ocorrencia_id, usuario_id)
);

-- 6. ROTA
CREATE TABLE IF NOT EXISTS rota (
    id SERIAL PRIMARY KEY,
    usuario_id INT REFERENCES usuario(id) ON DELETE SET NULL,
    origem_local_id INT REFERENCES local(id) ON DELETE CASCADE,
    destino_local_id INT REFERENCES local(id) ON DELETE CASCADE,
    modo_transporte VARCHAR(40) DEFAULT 'carro', -- 'carro', 'moto', 'pe', 'pcd'
    distancia_km DECIMAL(8, 2) NOT NULL,
    tempo_estimado_minutos INT NOT NULL,
    desvio_aplicado BOOLEAN DEFAULT FALSE,
    status VARCHAR(40) DEFAULT 'calculada', -- 'calculada', 'em_andamento', 'concluida', 'cancelada'
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 7. ALERTA
CREATE TABLE IF NOT EXISTS alerta (
    id SERIAL PRIMARY KEY,
    rota_id INT REFERENCES rota(id) ON DELETE CASCADE,
    usuario_id INT REFERENCES usuario(id) ON DELETE CASCADE,
    ocorrencia_id INT REFERENCES ocorrencia(id) ON DELETE SET NULL,
    tipo_alerta VARCHAR(50) DEFAULT 'ocorrencia', -- 'ocorrencia', 'chuva_intensa', 'ponto_cronico'
    descricao TEXT NOT NULL,
    data_alerta TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 8. HISTORICO_OCORRENCIAS
CREATE TABLE IF NOT EXISTS historico_ocorrencias (
    id SERIAL PRIMARY KEY,
    local_id INT UNIQUE REFERENCES local(id) ON DELETE CASCADE,
    quantidade_total INT DEFAULT 0,
    quantidade_confirmadas INT DEFAULT 0,
    quantidade_contestadas INT DEFAULT 0,
    ultima_ocorrencia TIMESTAMP WITH TIME ZONE,
    descricao TEXT,
    data_atualizacao TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_ocorrencia_status_validade ON ocorrencia(status, validade);
CREATE INDEX IF NOT EXISTS idx_local_coords ON local(latitude, longitude);
CREATE INDEX IF NOT EXISTS idx_locais_cronicos_cidade ON locais_cronicos(cidade, ativo);
