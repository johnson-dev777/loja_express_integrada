# Loja Express — versão com localização e mapa de entrega

## Instalação

Abra a pasta do projeto no VS Code/terminal e execute:

```powershell
flutter pub get
flutter analyze
```

Para executar no Chrome:

```powershell
flutter run -d chrome
```

Para executar em um Android conectado:

```powershell
flutter devices
flutter run -d <ID_DO_DISPOSITIVO>
```

## Regras do Firestore

O arquivo `firestore.rules` contém as regras desta versão. Depois de revisar o conteúdo no projeto, execute:

```powershell
firebase login
firebase use loja-express-f673b
firebase deploy --only firestore:rules
```

A implantação das regras altera as permissões do banco em produção. Faça isso com as contas de admin, cliente e entregador disponíveis para validar os acessos.

## Localização e rotas

- O GPS é solicitado quando o cliente abre o carrinho.
- Se o GPS for negado ou não estiver disponível, o cliente ainda pode pesquisar um endereço ou selecionar o ponto diretamente no mapa.
- A busca e o endereço aproximado usam OpenStreetMap/Nominatim.
- A rota rodoviária incorporada na tela do entregador usa o serviço público OSRM.
- O botão de navegação externa continua abrindo o Google Maps.
- Não é necessário ativar faturamento do Google Cloud para a rota alternativa OSRM.

Nominatim e OSRM públicos têm limites e não oferecem SLA de produção. Para uso comercial com volume, planeje um provedor de geocodificação/rotas ou infraestrutura própria.

## Chaves do Google Maps

Os arquivos de configuração local são ignorados pelo Git no `.gitignore`:

- `android/local.properties`
- `ios/Flutter/GoogleMaps.xcconfig`
- `web/maps_api_key.js`

O histórico do Git do projeto já apresentou anteriormente uma chave em um commit. O `.gitignore` não apaga commits antigos: revise o histórico, restrinja e rotacione chaves expostas antes de publicar. As chaves de cliente do Google Maps podem ser observadas no aplicativo compilado/navegador; a proteção correta é restringi-las no Google Cloud por aplicativo Android (package + SHA-1), iOS (bundle ID) e domínio HTTP para web, além de habilitar apenas as APIs necessárias. Não coloque chaves privadas de servidor no Flutter.

## Etapas que faltam

Consulte `ETAPAS_PENDENTES.md`. A implementação de código não substitui testes reais no Firebase, Chrome, Android e iOS.
