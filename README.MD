# SafeRoute — Navegação Inteligente e Colaborativa

Aplicação Flutter para Android, iOS e Web, com API Node.js compartilhada e painel de gestão de locais com risco de alagamento. O projeto atende **Americana**, **Santa Bárbara d'Oeste**, **Nova Odessa** e **Sumaré (SP)**.

## 🚀 Como Executar

1. Inicie a API:
```bash
npm start
```
2. Gere a estrutura de plataformas uma vez, na pasta do app:
```bash
cd flutter_app
flutter create --platforms web,android,ios .
```
3. Em outro terminal, inicie o app Flutter Web:
```bash
flutter pub get
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3003/api
```
4. Para gerar o Web build servido junto da API em `http://localhost:3003`:
```bash
cd flutter_app
flutter build web --dart-define=API_BASE_URL=/api
```
O servidor prioriza `flutter_app/build/web` quando o build existe; se ainda não existir, mantém a interface web anterior como fallback.
O painel de gestão Flutter também fica disponível em `http://localhost:3003/admin.html` após o build.

Para executar em um dispositivo Android físico, substitua `localhost` pelo IP da máquina que executa a API:
```bash
flutter run --dart-define=API_BASE_URL=http://IP_DA_MAQUINA:3003/api
```

No aplicativo, abra **Gestão** para classificar os trechos pelo número de alagamentos históricos, criar/editar locais e moderar ocorrências. A contagem exibida é a frequência histórica informada no cadastro, não uma previsão estatística.

## 👤 Contas de Demonstração
- **Motorista:** `motorista@saferoute.com.br` / senha `123456` (ou botão *Entrar Rápido*)
- **Você também pode:** cadastrar novos usuários ou usar o **Acesso Rápido Anônimo** (somente leitura conforme RN01).

## ✅ Funcionalidades Implementadas (docSafeRoutes)
- **Login, Cadastro e Logout (RF01, RF02, RN01)** com controle de acesso para publicação de ocorrências.
- **Mapa Interativo Regional (RF03, RF08–RF10)** com ocorrências ativas e pontos crônicos de alagamento.
- **API de Clima & Alerta de Sistema de Chuvas**: consulta em tempo real à **Open-Meteo API** para as 4 cidades + emissão de alertas estilo CEMADEN/Defesa Civil.
- **Pesquisa de Endereços e Destinos (RF04)** + **Motor de Rotas Seguras e Alternativas (RF05, RF06, RF16, RF17, RN03, RN07, RN08)** com cálculo de desvios evitando pontos alagados/bloqueados e aviso quando não houver rota 100% livre.
- **Cálculo de rotas seguras** com modos carro, moto, a pé e acessível PCD.
- **Registro, Confirmação, Liberação de Via, Expiração Automática e Denúncia (RF11–RF14, RF18, RF20, RN02–RN06)**.
- **Histórico de Ocorrências por Local (RF19)** e painel de gestão integrado para cadastrar/editar locais crônicos, frequência anual de alagamentos e moderar alertas.
- **Flutter multiplataforma**: login/cadastro, mapa regional, clima, cálculo de rotas, reporte/validação colaborativa, histórico, moderação e gestão responsivos.
