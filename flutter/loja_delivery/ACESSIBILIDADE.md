# Acessibilidade — Loja Express

Este documento registra as melhorias de acessibilidade aplicadas ao código nesta versão.

## Melhorias implementadas

- Agrupamento de navegação por foco (`FocusTraversalGroup`) nas telas principais para manter uma ordem de foco previsível.
- Configuração global de dicas de ferramentas, campos com rótulos flutuantes e mensagens de erro com mais linhas.
- Rótulos dinâmicos nos controles de mostrar/ocultar senha e nos botões de quantidade e remoção do carrinho.
- Dicas de ferramentas nos botões que exibem apenas ícones.
- Dicas de preenchimento automático nos campos de autenticação e cadastro.
- Mensagens de carregamento, erros e mudanças de status expostas como regiões semânticas quando aplicável.
- Descrições semânticas para imagens de produtos, ações de adicionar ao carrinho, filtros e módulos administrativos.
- Status dos pedidos identificados por texto e sem depender somente de cores.
- Mapas visuais excluídos da árvore de leitura do leitor de tela quando não oferecem uma alternativa utilizável; as telas apresentam instruções, endereços e/ou coordenadas em texto.
- O mapa do pedido informa textualmente origem, destino, distância e duração estimada quando o serviço de rota retorna esses dados.
- A grade de produtos considera o fator de escala do texto para ampliar o espaço dos cartões.

## Testes manuais necessários

As alterações de código não substituem a validação com tecnologias assistivas. Antes da entrega, executar:

1. Android: ativar TalkBack e percorrer login, cadastro, recuperação de senha, loja, carrinho, pedidos, mapas e telas administrativas.
2. Android: ativar ampliação de fonte e testar pelo menos 1,3x e 2,0x; verificar cortes, sobreposição e rolagem.
3. Teclado físico/web: percorrer todos os controles com Tab e Shift+Tab; acionar botões com Enter/Espaço; verificar ordem de foco e foco visível.
4. Verificar contraste de texto, ícones, estados selecionados e botões nas telas reais.
5. Confirmar que os erros de formulários são anunciados e associados aos campos correspondentes.
6. Confirmar que os mapas podem ser utilizados sem gestos, escolhendo o endereço pela pesquisa e usando os controles de localização/centralização.
7. Repetir os fluxos com leitor de tela e fonte ampliada em um dispositivo real.

## Limitações conhecidas

- Não foi possível executar `flutter analyze`, `flutter test` nem testes em dispositivo nesta preparação, pois o ambiente de edição não dispõe do Flutter/Dart SDK.
- A cor, o contraste e o comportamento do Google Maps precisam de validação visual e com TalkBack em dispositivos reais.
- Os mapas têm alternativas textuais de endereço/coordenadas e pesquisa; a seleção livre de um ponto arbitrário diretamente no mapa continua sendo uma interação visual. Para acessibilidade completa, deve-se preferir a pesquisa de endereço.
- O teste automatizado que já existia no projeto é apenas um teste aritmético básico; ele não comprova acessibilidade nem os fluxos funcionais do aplicativo.

As melhorias implementadas são uma base de acessibilidade, não uma declaração de conformidade integral com WCAG ou qualquer certificação.
