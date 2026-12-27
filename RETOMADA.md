# Retomada · Cozy Home

## Prompt para continuar em outro chat

> Retome a integração de posicionamento de Vila do Ipê, issue #41, em português do Brasil. Use o repositório Creative-Capivara-Games/cozy-home. Preserve o trabalho local. Confira `git status` e os marcos 43 do guia e 46 do plano na branch `docs/home-grid`. Leia AGENTS.md, README.md, docs/IMPLEMENTATION_RUNBOOK.md, docs/V02_DIRECTION.md e tests/web/README.md.
>
> O v5 com migração gradual foi autorizado. O candidato no GitHub `validation/home-grid` (6f0c0f9) combina `feat/home-grid` (36d395d) e os testes protegidos `test/home-grid` (201b3f0). A grade está ativa sobre a #89, com 20 cm no piso e na parede, 10 cm nos apoios, 28 × 24 células de piso e perspectiva fixa de 20%. Preserve as posições antigas. O seletor de perspectiva fica apenas no estudo aprovado em 2eb6177. Não repita o comparativo. As quatro branches estão no GitHub. A #90 contém os testes isolados e a #91 serve exclusivamente para validar o conjunto. Mantenha as duas em rascunho. Nunca faça merge da #91. Nenhuma publicação da grade foi autorizada.
>
> Consulte o marco 43. As duas CIs passaram com 35 casos de desktop e 50 móveis em cada uma. A #90 teve 1.160 verificações nativas e a #91 teve 1.382. No mesmo pacote local 6f0c0f9, o arraste de 120 movimentos entre células não perdeu blocos em velocidade normal neste ambiente, mas houve perdas com lentidão simulada. Mantenha 150 ms. Aumentar para 300 ms não eliminou as perdas e atrasou o controle de música. O próximo passo é verificar o áudio, o alcance da última fileira e o cancelamento por rotação em um celular físico com uma versão autorizada da grade. Use um perfil descartável. A prévia da #89 não contém a grade. Aguarde autorização explícita para qualquer merge ou publicação. Não altere a #89 nem promova os rascunhos sem autorização.
>
> O protótipo de experiments/home/ui-review em 784fc5a foi aprovado e a autorização para implementar está registrada em 457e4dc. A #88 foi integrada à main em 7614324 com autorização para publicação automática dessa versão. A interface está na PR #89 aberta para revisão, branch `feat/home-controls-review` em 7703e96. Para a prévia, consulte o marco 29 do guia e o 32 do plano. Consulte as seis capturas da versão Godot em experiments/home/ui-review/README.md. Não refaça o estudo ou a sala. Preserve a sala aprovada, o catálogo legado de 240 × 180, a câmera, o inventário, a prateleira, o armário, as confirmações de pintura e os saves v1–v4.
>
> A CI da main (50774420732), o Firebase Hosting (50776137883) e os oito testes HTTPS passaram. Produção confirmou 7614324. A prévia pública da #89 em https://cozy-home-b3df0--pr-89-hv8xz3j1.web.app/ foi autorizada e verificada por HTTPS. A CI 50779159465 passou com 1.237 verificações nativas e 85 cenários Web. Os oito testes HTTPS da publicação 50781230060 passaram. O canal tinha expiração prevista em 24/12/2026 às 7h33 de Brasília. Não repita a publicação sem autorização. Essa prévia contém somente a interface anterior. Ela não inclui o posicionamento em grade. Avalie a grade separadamente. Registre o progresso e a próxima ação no guia e no plano a cada marco. Não crie worktrees. Faça merge ou publicação no Firebase somente com nova autorização explícita.

## Referências

- [#90](https://github.com/Creative-Capivara-Games/cozy-home/pull/90) · [CI dos testes](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/52151922098) · [#91](https://github.com/Creative-Capivara-Games/cozy-home/pull/91) · [CI integrada](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/52152004892)

- [Índice do handoff](docs/gameplay/room-art-handoff.md#handoff-index) · [Marco 43](docs/gameplay/room-art-handoff.md#placement-checkpoint-43) · [Diagnóstico](docs/gameplay/home-audio/README.md)

- [Prévia da #89](https://cozy-home-b3df0--pr-89-hv8xz3j1.web.app/) · [Identidade](https://cozy-home-b3df0--pr-89-hv8xz3j1.web.app/build-info.json) · [Roteiro para celular](docs/gameplay/room-art-handoff.md#physical-phone-review)
- [Capturas da interface implementada](experiments/home/ui-review/README.md) · [PR da interface #89](https://github.com/Creative-Capivara-Games/cozy-home/pull/89) · [PR de testes #88](https://github.com/Creative-Capivara-Games/cozy-home/pull/88)
- [Estudo aprovado e instruções para reproduzi-lo](experiments/home/ui-review/README.md) · [comparação](experiments/home/ui-review/overview.png) · [celular compacto](experiments/home/ui-review/compact.png)
- [Guia](docs/gameplay/room-art-handoff.md#checkpoints) · [plano](docs/gameplay/home-portrait-plan.md) · [issue #41](https://github.com/Creative-Capivara-Games/cozy-home/issues/41)
- Acompanhe o [build publicado](https://cozy-home-b3df0.web.app/build-info.json). A interface nova e o posicionamento devem permanecer fora da produção até nova autorização. A limpeza automática da prévia da #86 falhou. O canal ainda respondeu com HTTP 200 em 21/12/2026 às 10h04 UTC. Veja os marcos 15 e 26.
