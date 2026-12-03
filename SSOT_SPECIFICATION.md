[MODO: TELAS_PRONTAS_PROGRAMACAO_DIRETA]

# SafeRoute

## 1. VISÃO GERAL DO PRODUTO:
- **Nome do sistema:** SafeRoute
- **Proposta de valor, público-alvo e problema que resolve:** Aplicativo de navegação e colaboração comunitária em tempo real para alerta e desvio de alagamentos, enchentes, obras e interdições nas cidades de Americana, Santa Bárbara d'Oeste, Nova Odessa e Sumaré. Destinado a motoristas e motociclistas que necessitam de rotas seguras durante períodos de chuvas intensas e ocorrências urbanas.

## 2. REGRAS DE NEGÓCIO E MOTORES DE CÁLCULO:
- **RN01 - Cadastro de Alertas Georreferenciados:** O usuário seleciona a categoria da ocorrência (Alagamento, Enchente, Obra, Interdição), insere uma descrição opcional e envia a ocorrência vinculada às coordenadas GPS atuais.
- **RN02 - Moderação de Ocorrências:** Alertas enviados entram com status `pendente` ou `validado` para exibição instantânea no mapa dos demais usuários da região.
- **RN03 - Roteamento Dinâmico:** O sistema calcula rotas alternativas evitando pontos com alertas ativos em um raio inferior a 50 metros.

## 3. PERFIS DE USUÁRIO E MATRIZ DE PERMISSÕES:
- **Motorista / Motociclista (Mobile App - Android/iOS):** Visualização de mapa, pesquisa de rotas e envio de alertas rápidos via botão flutuante.
- **Administrador / Gestor (Painel Web - Desktop/Tablet):** Acesso ao painel administrativo para aprovação ou remoção de falsos alertas e monitoramento estatístico.

## 4. ARQUITETURA DE TELAS E DESIGN SYSTEM:
- **Preservação Absoluta das Telas Fornecidas:** Utilização exata da estrutura visual extraída de `docSaferoutes.docx` e da imagem `image.png` (Dark mode nativo, paleta de cores escuras `#0B090A`, cards em `#161A1D`, destaques em azul ciano `#00B4D8` e vermelho de alerta `#E63946`).

## 5. ARQUITETURA TÉCNICA E STACK (DIRECIONADO AO ANTIGRAVITY):
- **Linguagem / Framework:** TypeScript, React Native / Expo (Mobile) + Next.js App Router (Painel Web).
- **Banco de Dados:** PostgreSQL com extensão PostGIS (via Supabase).

### Schema do Banco de Dados (PostgreSQL / Supabase)
```sql
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name VARCHAR(255) NOT NULL,
    email VARCHAR(255) UNIQUE NOT NULL,
    role VARCHAR(50) DEFAULT 'driver',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE TABLE occurrences (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE CASCADE,
    type VARCHAR(50) NOT NULL, -- 'alagamento', 'enchente', 'obra', 'interdicao'
    description TEXT,
    latitude DECIMAL(10, 8) NOT NULL,
    longitude DECIMAL(11, 8) NOT NULL,
    city VARCHAR(100) NOT NULL,
    status VARCHAR(50) DEFAULT 'pendente',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX idx_occurrences_lat_lng ON occurrences(latitude, longitude);
```

### Endpoints da API REST (Backend / Next.js API Routes)
- `GET /api/occurrences` — Retorna todas as ocorrências ativas nas regiões atendidas.
- `POST /api/occurrences` — Registra um novo alerta colaborativo via GPS.
- `PATCH /api/occurrences/:id/moderate` — (Admin) Aprova ou remove um alerta reportado.

---

## 6. CONTRATO DE IMPLEMENTAÇÃO E CÓDIGO-FONTE COMPLETO

### 1. Aplicativo Mobile (`App.tsx` - React Native / Expo)
*Implementação 100% fiel ao layout fornecido no wireframe (`image.png`), contendo barra de busca superior, card de rota segura, botão flutuante (FAB) de reporte e modal em grade 2x2.*

```tsx
import React, { useState } from 'react';
import { 
  StyleSheet, Text, View, TouchableOpacity, SafeAreaView, 
  Modal, TextInput, StatusBar, Dimensions 
} from 'react-native';
import { Ionicons, MaterialCommunityIcons } from '@expo/vector-icons';

export default function App() {
  const [modalVisible, setModalVisible] = useState(false);
  const [selectedReport, setSelectedReport] = useState<string | null>(null);
  const [description, setDescription] = useState('');
  const [searchDestination, setSearchDestination] = useState('');

  const reportOptions = [
    { id: 'alagamento', title: 'Alagamento', icon: 'water-alert', color: '#E63946', desc: 'Água acumulada na via' },
    { id: 'enchente', title: 'Enchente', icon: 'waves', color: '#1d3557', desc: 'Transbordamento de córrego' },
    { id: 'obra', title: 'Obras na Via', icon: 'cone', color: '#F4A261', desc: 'Manutenção ou reforma' },
    { id: 'interdicao', title: 'Interdição', icon: 'close-octagon', color: '#e76f51', desc: 'Via totalmente bloqueada' },
  ];

  const handleSendReport = () => {
    alert(`Alerta de [${selectedReport?.toUpperCase()}] enviado com sucesso! Registrado para Americana, SBO, Nova Odessa e Sumaré.`);
    setModalVisible(false);
    setSelectedReport(null);
    setDescription('');
  };

  return (
    <SafeAreaView style={styles.container}>
      <StatusBar barStyle="light-content" backgroundColor="#0B090A" />
      
      <View style={styles.mapContainer}>
        {/* Barra de Pesquisa Superior */}
        <View style={styles.searchBarWrapper}>
          <Ionicons name="search" size={20} color="#00B4D8" />
          <TextInput 
            style={styles.searchInput}
            placeholder="Para onde vamos em Americana / SBO?"
            placeholderTextColor="#ADB5BD"
            value={searchDestination}
            onChangeText={setSearchDestination}
          />
          <Ionicons name="mic" size={20} color="#ADB5BD" />
        </View>

        {/* Centro do Mapa / GPS */}
        <View style={styles.mapCenterContent}>
          <View style={styles.gpsPulseRing}>
            <Ionicons name="navigate" size={36} color="#00B4D8" />
          </View>
          <Text style={styles.mapCenterText}>SafeRoute — Navegação Inteligente</Text>
          <Text style={styles.mapSubText}>Americana • SBO • Nova Odessa • Sumaré</Text>
        </View>

        {/* Card de Rota Alternativa Segura */}
        <View style={styles.routeCard}>
          <View style={styles.routeIconWrapper}>
            <MaterialCommunityIcons name="navigation" size={22} color="#03045E" />
          </View>
          <View style={{ marginLeft: 12, flex: 1 }}>
            <Text style={styles.routeTitle}>Rota Segura Ativa 🧭</Text>
            <Text style={styles.routeSubtitle}>Desviando de alagamento na Av. Bandeirantes</Text>
          </View>
        </View>

        {/* Botão Flutuante (FAB) de Reporte */}
        <TouchableOpacity style={styles.fabReportButton} onPress={() => setModalVisible(true)}>
          <Ionicons name="warning" size={24} color="#FFFFFF" />
          <Text style={styles.fabText}>Reportar Alerta</Text>
        </TouchableOpacity>
      </View>

      {/* Modal de Reporte Rápido */}
      <Modal animationType="slide" transparent={true} visible={modalVisible} onRequestClose={() => setModalVisible(false)}>
        <View style={styles.modalOverlay}>
          <View style={styles.modalContent}>
            <View style={styles.dragHandle} />
            <Text style={styles.modalTitle}>O que está acontecendo na via?</Text>
            <Text style={styles.modalSubtitle}>Sua colaboração protege motoristas da região.</Text>

            <View style={styles.gridReport}>
              {reportOptions.map((item) => (
                <TouchableOpacity 
                  key={item.id} 
                  style={[
                    styles.reportCardItem, 
                    { 
                      borderColor: selectedReport === item.id ? item.color : '#212529',
                      backgroundColor: selectedReport === item.id ? `${item.color}20` : '#0B090A' 
                    }
                  ]}
                  onPress={() => setSelectedReport(item.id)}
                >
                  <MaterialCommunityIcons name={item.icon as any} size={30} color={item.color} />
                  <Text style={styles.reportCardTitle}>{item.title}</Text>
                  <Text style={styles.reportCardDesc}>{item.desc}</Text>
                </TouchableOpacity>
              ))}
            </View>

            <TextInput 
              style={styles.descriptionInput}
              placeholder="Detalhes opcionais (ex: altura da água, pista interditada)..."
              placeholderTextColor="#ADB5BD"
              value={description}
              onChangeText={setDescription}
            />

            <TouchableOpacity 
              style={[styles.confirmButton, { backgroundColor: selectedReport ? '#00B4D8' : '#212529' }]}
              disabled={!selectedReport}
              onPress={handleSendReport}
            >
              <Text style={[styles.confirmButtonText, { color: selectedReport ? '#03045E' : '#6c757d' }]}>
                Enviar Alerta Instantâneo
              </Text>
            </TouchableOpacity>

            <TouchableOpacity style={styles.closeButtonModal} onPress={() => setModalVisible(false)}>
              <Text style={styles.closeButtonText}>Cancelar</Text>
            </TouchableOpacity>
          </View>
        </View>
      </Modal>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#0B090A' },
  mapContainer: { flex: 1, position: 'relative', justifyContent: 'space-between', padding: 16 },
  searchBarWrapper: {
    marginTop: 20, backgroundColor: '#161A1D', flexDirection: 'row', alignItems: 'center',
    paddingHorizontal: 16, paddingVertical: 14, borderRadius: 16, borderWidth: 1, borderColor: '#212529', elevation: 6
  },
  searchInput: { flex: 1, color: '#F8F9FA', marginLeft: 12, fontSize: 14 },
  mapCenterContent: { alignItems: 'center', justifyContent: 'center' },
  gpsPulseRing: {
    width: 70, height: 70, borderRadius: 35, backgroundColor: '#00B4D820',
    alignItems: 'center', justifyContent: 'center', borderWidth: 1, borderColor: '#00B4D850', marginBottom: 12
  },
  mapCenterText: { color: '#F8F9FA', fontSize: 16, fontWeight: 'bold' },
  mapSubText: { color: '#ADB5BD', fontSize: 12, marginTop: 2 },
  routeCard: {
    backgroundColor: '#161A1D', flexDirection: 'row', alignItems: 'center',
    padding: 16, borderRadius: 16, borderWidth: 1, borderColor: '#00B4D8', marginBottom: 80
  },
  routeIconWrapper: { backgroundColor: '#00B4D8', padding: 10, borderRadius: 12 },
  routeTitle: { color: '#F8F9FA', fontWeight: 'bold', fontSize: 14 },
  routeSubtitle: { color: '#ADB5BD', fontSize: 11, marginTop: 2 },
  fabReportButton: {
    position: 'absolute', bottom: 25, alignSelf: 'center', backgroundColor: '#E63946',
    flexDirection: 'row', alignItems: 'center', paddingVertical: 15, paddingHorizontal: 30,
    borderRadius: 30, elevation: 10, shadowColor: '#E63946', shadowOffset: { width: 0, height: 4 }, shadowOpacity: 0.5, shadowRadius: 6
  },
  fabText: { color: '#FFFFFF', fontWeight: 'bold', fontSize: 16, marginLeft: 8 },
  modalOverlay: { flex: 1, justifyContent: 'flex-end', backgroundColor: 'rgba(0, 0, 0, 0.75)' },
  modalContent: {
    backgroundColor: '#161A1D', borderTopLeftRadius: 28, borderTopRightRadius: 28,
    padding: 24, borderTopWidth: 1, borderColor: '#212529'
  },
  dragHandle: { width: 40, height: 4, backgroundColor: '#212529', borderRadius: 2, alignSelf: 'center', marginBottom: 16 },
  modalTitle: { color: '#F8F9FA', fontSize: 18, fontWeight: 'bold', textAlign: 'center' },
  modalSubtitle: { color: '#ADB5BD', fontSize: 12, textAlign: 'center', marginTop: 4, marginBottom: 16 },
  gridReport: { flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between', marginBottom: 12 },
  reportCardItem: { width: '48%', borderRadius: 14, padding: 14, borderWidth: 2, marginBottom: 12, alignItems: 'flex-start' },
  reportCardTitle: { color: '#F8F9FA', fontWeight: 'bold', fontSize: 14, marginTop: 8 },
  reportCardDesc: { color: '#ADB5BD', fontSize: 10, marginTop: 2 },
  descriptionInput: {
    backgroundColor: '#0B090A', borderWidth: 1, borderColor: '#212529', borderRadius: 12,
    paddingHorizontal: 14, paddingVertical: 12, color: '#F8F9FA', fontSize: 12, marginBottom: 16
  },
  confirmButton: { padding: 15, borderRadius: 12, alignItems: 'center', marginBottom: 10 },
  confirmButtonText: { fontWeight: 'bold', fontSize: 15 },
  closeButtonModal: { padding: 10, alignItems: 'center' },
  closeButtonText: { color: '#ADB5BD', fontSize: 13 }
});
```

### 2. Painel Administrativo Web (`src/app/page.tsx` - Next.js & Tailwind CSS)
*Painel completo para gestão e moderação dos alertas em Americana, Santa Bárbara d'Oeste, Nova Odessa e Sumaré.*

```tsx
'use client';

import React, { useState } from 'react';
import { 
  AlertTriangle, MapPin, Users, CheckCircle, XCircle, Menu, 
  Navigation, LogOut, Search 
} from 'lucide-react';

export default function SafeRouteAdmin() {
  const [activeTab, setActiveTab] = useState('occurrences');
  const [occurrences, setOccurrences] = useState([
    { id: '1', type: 'Alagamento', city: 'Americana', description: 'Avenida Bandeirantes altura do nº 1200 intransitável', time: '10 min atrás', status: 'Pendente', reporter: 'Carlos Silva' },
    { id: '2', type: 'Obra', city: 'Santa Bárbara d\'Oeste', description: 'Manutenção na ponte Roldão Jorge Ferreira', time: '25 min atrás', status: 'Validado', reporter: 'Ana Souza' },
    { id: '3', type: 'Enchente', city: 'Sumaré', description: 'Região da Vila Diva próxima ao Ribeirão Quilombo', time: '1 hora atrás', status: 'Pendente', reporter: 'Marcos Lima' },
    { id: '4', type: 'Interdição', city: 'Nova Odessa', description: 'Passagem inferior de córrego bloqueada', time: '2 horas atrás', status: 'Validado', reporter: 'Defesa Civil' },
  ]);

  const [searchTerm, setSearchTerm] = useState('');

  const handleModerate = (id: string, newStatus: string) => {
    setOccurrences(occurrences.map(occ => occ.id === id ? { ...occ, status: newStatus } : occ));
  };

  const filteredOccurrences = occurrences.filter(occ => 
    occ.city.toLowerCase().includes(searchTerm.toLowerCase()) ||
    occ.type.toLowerCase().includes(searchTerm.toLowerCase()) ||
    occ.description.toLowerCase().includes(searchTerm.toLowerCase())
  );

  return (
    <div className="flex h-screen bg-[#0B090A] text-[#F8F9FA] font-sans overflow-hidden">
      <aside className="w-64 bg-[#161A1D] border-r border-[#212529] flex flex-col justify-between hidden md:flex">
        <div>
          <div className="p-6 flex items-center gap-3 border-b border-[#212529]">
            <div className="bg-[#00B4D8] p-2.5 rounded-xl text-[#03045E]">
              <Navigation size={22} className="transform rotate-45" />
            </div>
            <div>
              <h1 className="text-lg font-bold tracking-wide text-white">SafeRoute</h1>
              <p className="text-xs text-[#00B4D8]">Gestão Urbana & Tráfego</p>
            </div>
          </div>

          <nav className="p-4 space-y-1.5">
            <button onClick={() => setActiveTab('occurrences')} className="w-full flex items-center gap-3 px-4 py-3 rounded-xl font-medium text-sm bg-[#00B4D8]/15 text-[#00B4D8] border border-[#00B4D8]/30">
              <AlertTriangle size={18} /> Ocorrências & Alertas
            </button>
            <button onClick={() => setActiveTab('users')} className="w-full flex items-center gap-3 px-4 py-3 rounded-xl font-medium text-sm text-[#ADB5BD] hover:bg-[#212529]">
              <Users size={18} /> Motoristas Colaboradores
            </button>
          </nav>
        </div>

        <div className="p-4 border-t border-[#212529]">
          <div className="flex items-center justify-between">
            <div>
              <p className="text-xs font-semibold text-white">Admin Master</p>
              <p className="text-[10px] text-[#ADB5BD]">admin@saferoute.com.br</p>
            </div>
            <button className="text-[#E63946] hover:opacity-80 p-2" title="Sair"><LogOut size={18} /></button>
          </div>
        </div>
      </aside>

      <main className="flex-1 flex flex-col overflow-y-auto">
        <header className="h-16 border-b border-[#212529] bg-[#161A1D] flex items-center justify-between px-6">
          <div className="flex items-center gap-4">
            <button className="md:hidden text-[#ADB5BD]"><Menu size={24} /></button>
            <h2 className="text-base font-bold text-white">Painel de Moderação — Americana, SBO, Nova Odessa e Sumaré</h2>
          </div>
          <span className="flex items-center gap-1.5 bg-green-500/10 text-green-400 border border-green-500/20 text-xs px-3 py-1 rounded-full font-semibold">
            <span className="w-2 h-2 rounded-full bg-green-400 animate-pulse"></span> Sistema Online
          </span>
        </header>

        <div className="p-8">
          <div className="grid grid-cols-1 md:grid-cols-4 gap-6 mb-8">
            <div className="bg-[#161A1D] p-5 rounded-2xl border border-[#212529]">
              <p className="text-[#ADB5BD] text-xs font-medium">Alertas Ativos</p>
              <h3 className="text-2xl font-bold mt-2 text-[#E63946]">14</h3>
            </div>
            <div className="bg-[#161A1D] p-5 rounded-2xl border border-[#212529]">
              <p className="text-[#ADB5BD] text-xs font-medium">Cidades Monitoradas</p>
              <h3 className="text-2xl font-bold mt-2 text-[#00B4D8]">4 Municípios</h3>
            </div>
            <div className="bg-[#161A1D] p-5 rounded-2xl border border-[#212529]">
              <p className="text-[#ADB5BD] text-xs font-medium">Motoristas Conectados</p>
              <h3 className="text-2xl font-bold mt-2 text-[#F4A261]">1,420</h3>
            </div>
            <div className="bg-[#161A1D] p-5 rounded-2xl border border-[#212529]">
              <p className="text-[#ADB5BD] text-xs font-medium">Moderação Pendente</p>
              <h3 className="text-2xl font-bold mt-2 text-yellow-400">2 Alertas</h3>
            </div>
          </div>

          <div className="bg-[#161A1D] rounded-2xl border border-[#212529] overflow-hidden">
            <div className="p-6 border-b border-[#212529] flex flex-col md:flex-row items-center justify-between gap-4">
              <h3 className="font-bold text-base text-white">Ocorrências Reportadas em Tempo Real</h3>
              <div className="relative w-full md:w-64">
                <Search className="absolute left-3 top-2.5 text-[#ADB5BD]" size={16} />
                <input 
                  type="text" 
                  placeholder="Filtrar por cidade ou tipo..." 
                  value={searchTerm}
                  onChange={(e) => setSearchTerm(e.target.value)}
                  className="w-full bg-[#0B090A] border border-[#212529] rounded-xl pl-9 pr-4 py-2 text-xs text-white placeholder-[#ADB5BD] focus:outline-none focus:border-[#00B4D8]"
                />
              </div>
            </div>

            <div className="overflow-x-auto">
              <table className="w-full text-left border-collapse">
                <thead>
                  <tr className="border-b border-[#212529] text-[#ADB5BD] text-xs uppercase tracking-wider">
                    <th className="p-4 font-semibold">Tipo</th>
                    <th className="p-4 font-semibold">Cidade</th>
                    <th className="p-4 font-semibold">Descrição da Via</th>
                    <th className="p-4 font-semibold">Colaborador</th>
                    <th className="p-4 font-semibold">Tempo</th>
                    <th className="p-4 font-semibold">Status</th>
                    <th className="p-4 font-semibold text-right">Ações</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#212529] text-xs">
                  {filteredOccurrences.map((item) => (
                    <tr key={item.id} className="hover:bg-[#212529]/40 transition-colors">
                      <td className="p-4 font-medium flex items-center gap-2">
                        <span className={`w-2.5 h-2.5 rounded-full ${item.type === 'Alagamento' ? 'bg-[#E63946]' : item.type === 'Obra' ? 'bg-[#F4A261]' : item.type === 'Enchente' ? 'bg-blue-500' : 'bg-purple-500'}`}></span>
                        <span className="text-white font-semibold">{item.type}</span>
                      </td>
                      <td className="p-4 text-[#ADB5BD] font-medium">{item.city}</td>
                      <td className="p-4 text-white max-w-xs truncate">{item.description}</td>
                      <td className="p-4 text-[#ADB5BD]">{item.reporter}</td>
                      <td className="p-4 text-[#ADB5BD]">{item.time}</td>
                      <td className="p-4">
                        <span className={`px-2.5 py-1 rounded-full text-[10px] font-bold ${item.status === 'Validado' ? 'bg-green-500/15 text-green-400 border border-green-500/30' : 'bg-yellow-500/15 text-yellow-400 border border-yellow-500/30'}`}>
                          {item.status}
                        </span>
                      </td>
                      <td className="p-4 text-right space-x-2">
                        <button onClick={() => handleModerate(item.id, 'Validado')} className="px-3 py-1.5 bg-green-600/15 text-green-400 border border-green-600/30 rounded-lg hover:bg-green-600/30 font-medium">Aprovar</button>
                        <button onClick={() => handleModerate(item.id, 'Removido')} className="px-3 py-1.5 bg-[#E63946]/15 text-[#E63946] border border-[#E63946]/30 rounded-lg hover:bg-[#E63946]/30 font-medium">Remover</button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </div>
      </main>
    </div>
  );
}
```