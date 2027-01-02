# Retomada · Cozy Home

## Retomar agora · revisão da Mel em celular

> Continue em `feat/mel-home`. A revisão foi iniciada. Use o [roteiro de seis tarefas](experiments/mel-ui/Teste-Celular.html) em uma partida de teste antes de mostrar as sugestões do caderno. Registre o aparelho, o primeiro toque e qualquer ajuda. Baixe as notas antes de fechar. A avaliação em celular físico e as decisões de interface continuam pendentes.

A [revisão de toque](docs/gameplay/mel-ui-review.md#touch-review) mostrou que um deslocamento horizontal de 6 px no sofá pode selecionar ou mover conforme a largura da tela. Guardar a prateleira também guarda os livros e os envia para a segunda página na partida inicial. O tapete ficou junto dos demais cartões e pôde ser guardado e restaurado sozinho. Verifique esses comportamentos com o jogador antes de alterar os controles.

## Validação Web local concluída

> Continue em `feat/mel-home`. A Sala Mel com save v6 passou na validação local. Leia o [handoff](docs/gameplay/diorama-handoff.md#checkpoint-web) e use o [caderno de revisão](experiments/mel-ui/Mel-Revisao-UI.html) para a avaliação em celular físico. Exporte as notas antes de fechar a página. As decisões de interface continuam em aberto.

O jogo `a4eab79` foi validado com os testes de `test/mel-home` em `83b4c3e`. Passaram 1.507 verificações Godot, quatro testes do pacote, 38 cenários no desktop e 50 no Chromium com toque emulado. Os 12 cenários exclusivos de tela móvel passaram na emulação. Conferimos os nove arquivos do ZIP contra o manifesto e validamos a navegação e a exportação do caderno em três larguras.

A cópia temporária dos testes foi retirada. Para repetir a validação completa, combine as duas versões em uma pasta descartável conforme o handoff. A revisão dos testes protegidos e a CI remota seguem pendentes. Sem push, merge ou publicação.

## Vila do Ipê v0.3 · Mel como única sala

> Retome a branch local `feat/mel-home`. O responsável aprovou substituir a sala frontal pela Mel e dispensou a migração dos dados anteriores à troca. Mantenha o progresso das novas partidas. Leia `AGENTS.md` e o [handoff](docs/gameplay/diorama-handoff.md#mel-cutover).

> Preserve **Personalizar** ao selecionar uma peça, as abas **Guardados** e **Na sala** e o tapete como item decorativo. A revisão em `cb9bdb1` usou a tela frontal. As sete sugestões estão arquivadas. “Posição salva” junto de um X e a ação “Pronto” eram dessa tela. Use o diorama para toda avaliação de casa e de recompensas.

> A autorização de preview do [PR #100](https://github.com/Creative-Capivara-Games/cozy-home/pull/100) já foi usada. Não faça merge nem publique outra versão sem autorização.

### Candidata local

O commit `a4eab79` liga a sala à Vila e às histórias. Entre por **Novo jogo** ou **Continuar**. As partidas começam com nove peças, seis delas na sala. O cartaz e a estatueta são recompensas. O perfil novo usa `cozy-home-mel` na Web e `user://mel` no computador. Não há importação nem exclusão das partidas antigas.

Os testes protegidos estão na branch local `test/mel-home`, separada do jogo. Consulte os resultados e o procedimento de validação conjunta no [handoff](docs/gameplay/diorama-handoff.md#mel-cutover). Os cenários Web de câmera, controles e tamanhos de tela foram adaptados em `83b4c3e`. Mantenha a cobertura antes de pedir a revisão dos testes e rodar a CI completa.

### Revisão dedicada da interface

Use a versão integrada para registrar a experiência em celular, da primeira entrada ao retorno das histórias. Revise o toque para selecionar, a descoberta de **Personalizar**, a leitura das cores, o tapete entre as demais peças, as abas e páginas, o espaço para gestos e o retorno com uma recompensa. Registre as dificuldades com uma captura e a ação que as causou. Deixe as decisões visuais finais para essa revisão.

## Histórico dos testes da Sala Mel

> A mecânica da [Fase 3C](https://github.com/Creative-Capivara-Games/cozy-home/pull/99) foi aprovada no preview de `5463614`.

> A [Fase 3B](https://github.com/Creative-Capivara-Games/cozy-home/pull/98) com o tapete editável foi aprovada no preview de `90c8c58`.

> A [Fase 3A](docs/gameplay/mel-playtest.md) foi testada no commit `f466cf7` do [PR #97](https://github.com/Creative-Capivara-Games/cozy-home/pull/97). A autorização cobriu um único preview de três dias. Não renove, publique outra versão ou faça merge sem nova autorização.

## Histórico do estudo de diorama

> Retome `Creative-Capivara-Games/cozy-home` pela versão mais recente da branch `feat/diorama-v03`. Leia [o handoff do diorama](docs/gameplay/diorama-handoff.md), `AGENTS.md` e [o guia do Blender](art/diorama/README.md). O acabamento escolhido é Mel. Confira o checkpoint da Fase 2 e as instruções para reproduzir a montagem por peças. A sala frontal continua disponível. Não faça merge nem publique no Firebase.

## Histórico da sala frontal v0.2

> Retome o Cozy Home em `Creative-Capivara-Games/cozy-home`. Busque a versão mais recente da branch `art/room-master` e leia primeiro [o guia de retomada](docs/gameplay/room-art-handoff.md), especialmente o último checkpoint. Confira também `AGENTS.md`, `docs/V02_DIRECTION.md` e as skills `cozy-art-production` e `cozy-art-review`. Continue a execução do ponto registrado. Recrie a sala em retrato a partir de uma composição original única, com escala humana, luz e perspectiva coerentes. Extraia dela teto, parede e chão personalizáveis, preservando a geometria jogável e os saves. Valide a sala mobiliada no Godot, no celular emulado e no desktop. Atualize o guia e envie cada marco para a mesma branch remota. Os testes protegidos estão na #87. Não faça merge nem publique no Firebase sem minha autorização.
