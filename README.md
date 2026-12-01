# Loja Express — integração Flutter + FastAPI + Firebase

Esta entrega mantém o aplicativo Flutter e o backend Cardápio IFPI existentes, adicionando uma rota específica para criação segura de pedidos do Loja Express.

## O que foi alterado

- O Flutter continua usando Firebase Authentication para login e Firestore para acompanhar produtos e pedidos.
- Ao confirmar o carrinho, o Flutter envia ao FastAPI o token Firebase, IDs dos produtos, quantidades e endereço/localização. Não envia preços nem total.
- O FastAPI valida o ID token com Firebase Admin SDK, verifica se o perfil `usuarios/{uid}` existe, está ativo e tem `perfil == "cliente"`.
- O FastAPI lê `produtos/{produtoId}` no Firestore, valida disponibilidade e preço, calcula o total com precisão decimal e cria o documento em `pedidos` com o mesmo formato que as telas atuais consultam.
- As regras do Firestore bloqueiam a criação direta de pedidos pelo cliente. O Firebase Admin SDK do servidor pode gravar, pois opera com credenciais administrativas.
- As rotas SQLModel/Alembic do Cardápio IFPI não foram removidas nem substituídas.

## 1. Preparar o backend

No Windows PowerShell, entre na pasta `backend`:

```powershell
cd backend
py -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
Copy-Item .env.example .env
alembic upgrade head
```

O `.env.example` usa SQLite local por padrão. Se você já tem outro banco configurado, mantenha sua `DATABASE_URL`. Acrescente:

```env
FIREBASE_PROJECT_ID=loja-express-f673b
GOOGLE_APPLICATION_CREDENTIALS=C:/caminho/seguro/service-account.json
```

Crie uma conta de serviço no projeto Firebase `loja-express-f673b`, baixe o JSON e guarde-o fora do repositório. Não o coloque no Flutter, no ZIP público, no Git ou em uma pasta servida pela API. Alternativamente, configure `FIREBASE_SERVICE_ACCOUNT_JSON` com o conteúdo JSON completo como variável secreta do ambiente de hospedagem.

Inicie a API:

```powershell
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Documentação Swagger: `http://127.0.0.1:8000/docs`.

## 2. Configurar o Flutter

Na pasta `flutter/loja_delivery`:

Os arquivos locais com chaves de Google Maps foram retirados deste pacote por segurança. Preserve seus arquivos locais se já os possui. Se estiver montando o projeto em outra máquina, copie `android/local.properties.example` para `android/local.properties`, ajuste os caminhos do SDK Flutter/Android e informe sua chave Android. Copie `web/maps_api_key.js.example` para `web/maps_api_key.js` e informe a chave Web. Em `ios/Flutter/GoogleMaps.xcconfig`, substitua o marcador pela chave iOS antes de compilar para iOS. Esses arquivos devem permanecer ignorados pelo Git.

```powershell
flutter pub get
```

A URL padrão no código é `http://10.0.2.2:8000`, apropriada para Android Emulator. Para Flutter Web, use `http://127.0.0.1:8000`; para celular físico, use o IP local do computador na mesma rede Wi-Fi; para produção, use a URL HTTPS da API.

Exemplos:

```powershell
# Android Emulator (padrão)
flutter run

# Flutter Web local
flutter run -d chrome --dart-define=LOJA_EXPRESS_API_URL=http://127.0.0.1:8000

# Android físico: substitua pelo IPv4 do computador na rede local
flutter run --dart-define=LOJA_EXPRESS_API_URL=http://192.168.0.10:8000
```

Em produção, use HTTPS. Não publique a API em HTTP aberto.

## 3. Publicar as regras do Firestore

O arquivo `flutter/loja_delivery/firestore.rules` bloqueia `create` direto na coleção `pedidos`. Revise o arquivo e publique-o no projeto `loja-express-f673b`:

```powershell
firebase deploy --only firestore:rules
```

Atenção: depois da publicação, pedidos novos só poderão ser criados pelo FastAPI. Não publique as regras antes de configurar e testar a API, para não interromper a criação de pedidos no app em uso.

## 4. Testes

Na pasta `backend`:

```powershell
pytest -q
```

Foram acrescentados testes unitários para cálculo do total com preço do Firestore, produto indisponível/inexistente, rejeição de preço/total enviados pelo app e IDs duplicados. Os testes não substituem um teste de integração com um projeto Firebase real.

## 5. Formato esperado no Firestore

- `usuarios/{uid}`: `perfil: "cliente"` e `ativo: true` para permitir pedidos.
- `produtos/{id}`: `id`, `nome`, `descricao`, `preco`, `imagem` e `disponibilidade`.
- `pedidos/{pedidoId}`: `clienteUid`, `produtos`, `total`, `latitude`, `longitude`, `endereco`, `complemento`, `referencia`, `dataPedido` e `status`.

O endpoint é `POST /integracao/loja-express/pedidos` e exige `Authorization: Bearer <Firebase ID Token>`.

## Observações importantes

- O Firebase Admin SDK usa credencial administrativa e ignora as regras do Firestore. Por isso, mantenha a chave somente no servidor e proteja o ambiente onde ela está configurada.
- O servidor valida perfil/ativo, mas a autorização para atribuir entregadores e atualizar estados continua obedecendo às regras e aos fluxos já existentes no aplicativo.
- A API existente ainda usa SQLite por padrão para as rotas didáticas do Cardápio IFPI. Esta integração usa o Firestore diretamente para os pedidos do Loja Express; não migra automaticamente os dados SQLModel para Firestore.
- Para celular físico, a API precisa estar acessível pela rede local. Para uso externo, publique-a em um serviço HTTPS e configure o segredo de conta de serviço no painel do host.
- A chave de API do Firebase presente no `firebase_options.dart` é configuração pública do cliente; não é a chave privada de conta de serviço. Restrinja as chaves de API por aplicativo/API no Google Cloud.
