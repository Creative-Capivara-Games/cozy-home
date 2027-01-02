# Retomada · Cozy Home

## Vila do Ipê v0.3 · revisão geral da interface

> A personalização e a bandeja da Sala Mel foram aprovadas no preview do [PR #100](https://github.com/Creative-Capivara-Games/cozy-home/pull/100), commit `78656a7`. Preserve **Personalizar** ao selecionar uma peça e as abas **Guardados** e **Na sala**. O tapete fica junto às outras peças, acessível mesmo sob móveis. A Sala Mel continua sendo um teste sem salvamento.

> A revisão geral está pronta na branch local `docs/mel-ui-followup`. Abra a [comparação interativa](experiments/mel-ui/flow/index.html) no navegador ou gere `build/Vila-do-Ipe-UI.html` com `node experiments/mel-ui/flow/pack.mjs`. Leia o [handoff](docs/gameplay/diorama-handoff.md#main-game-review) e `AGENTS.md`. Aguardamos a avaliação das sete propostas antes de mudar o jogo. A prioridade sugerida é corrigir a exibição de “Posição salva” junto do X de um novo arraste inválido. O salvamento anterior foi preservado nos testes.

> O atalho **Decorar em casa** já abre a bandeja na última fala. **Concluir** volta à Vila. As propostas de rótulos e destaque da peça são simulações. Nenhuma mudança de interface foi integrada. Não faça merge, renove ou publique um preview sem autorização.

## Histórico dos testes da Sala Mel

> A mecânica da [Fase 3C](https://github.com/Creative-Capivara-Games/cozy-home/pull/99) foi aprovada no preview de `5463614`.

> A [Fase 3B](https://github.com/Creative-Capivara-Games/cozy-home/pull/98) com o tapete editável foi aprovada no preview de `90c8c58`.

> A [Fase 3A](docs/gameplay/mel-playtest.md) foi testada no commit `f466cf7` do [PR #97](https://github.com/Creative-Capivara-Games/cozy-home/pull/97). A autorização cobriu um único preview de três dias. Não renove, publique outra versão ou faça merge sem nova autorização.

## Histórico do estudo de diorama

> Retome `Creative-Capivara-Games/cozy-home` pela versão mais recente da branch `feat/diorama-v03`. Leia [o handoff do diorama](docs/gameplay/diorama-handoff.md), `AGENTS.md` e [o guia do Blender](art/diorama/README.md). O acabamento escolhido é Mel. Confira o checkpoint da Fase 2 e as instruções para reproduzir a montagem por peças. A sala frontal continua disponível. Não faça merge nem publique no Firebase.

## Histórico da sala frontal v0.2

> Retome o Cozy Home em `Creative-Capivara-Games/cozy-home`. Busque a versão mais recente da branch `art/room-master` e leia primeiro [o guia de retomada](docs/gameplay/room-art-handoff.md), especialmente o último checkpoint. Confira também `AGENTS.md`, `docs/V02_DIRECTION.md` e as skills `cozy-art-production` e `cozy-art-review`. Continue a execução do ponto registrado. Recrie a sala em retrato a partir de uma composição original única, com escala humana, luz e perspectiva coerentes. Extraia dela teto, parede e chão personalizáveis, preservando a geometria jogável e os saves. Valide a sala mobiliada no Godot, no celular emulado e no desktop. Atualize o guia e envie cada marco para a mesma branch remota. Os testes protegidos estão na #87. Não faça merge nem publique no Firebase sem minha autorização.
