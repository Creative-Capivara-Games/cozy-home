# Retomada · Cozy Home

## Prompt para continuar em outro chat

> Retome a integração de posicionamento de Vila do Ipê, issue #41, em português do Brasil. Use Creative-Capivara-Games/cozy-home. Confira `git status`, o marco 45 do guia e a entrada 48 do plano em `docs/home-grid`. Leia AGENTS.md, README.md, docs/IMPLEMENTATION_RUNBOOK.md, docs/V02_DIRECTION.md e tests/web/README.md. Preserve o trabalho local e não crie worktrees.
>
> O próximo lote de Decorar teve o plano e os sketches aprovados. Leia `docs/gameplay/home-decoration/README.md` em `docs/home-grid` e confira as cinco pranchas e a maquete. A #92 em 837b846 é a referência anterior ao lote. A implementação continua pendente. Isole o trabalho futuro da branch da #92, que pode publicar automaticamente após a CI.
>
> Priorize a seleção por toque curto. Remova a aba global Cores. Destaque o alvo e ofereça Guardar e Personalizar conforme aplicável. Preserve o arraste direto. Comece pelo sofá e pela parede, que só oferece Personalizar. Mostre a prévia local das oito cores, grave apenas em Aplicar e descarte ao cancelar. Original restaura apenas o alvo. Depois, cubra portas, vaso, cúpula e tábua. Preserve a cor ao guardar, recolocar e recarregar. Qualquer mudança de esquema ou compatibilidade exige decisão separada.
>
> Exiba na gaveta apenas as peças guardadas e recolha a gaveta vazia. Garanta acesso às peças sobrepostas na sala. Confirme antes de guardar um apoio ocupado e permita desfazer o conjunto. Teste tacos de 14 × 80 cm com juntas discretas, cerca de 13 larguras sob o sofá de 1,79 m, sem mudar a grade ou a câmera. Confira a escala no fundo, no centro e na frente.
>
> Para a entrega anterior, o responsável autorizou apenas o merge da #90 (testes), a publicação automática da main e a prévia pública da implementação por três dias. Produção em 87d1b37, sem a grade. A implementação está na #92 em `feat/home-grid` (837b846), com a interface da #89 e a base de testes da nova main. A #91 é só para validação histórica e nunca deve ser integrada. As CIs e as verificações HTTPS da main e da #92 passaram. Não faça merge da #89, #91 ou #92. Não renove a publicação sem nova autorização explícita.
>
> Ainda falta registrar os testes físicos da versão anterior no celular. Se o canal estiver ativo, use https://cozy-home-b3df0--pr-92-uqahxuyh.web.app/ e confirme o commit 837b846 em build-info.json. O canal expira em 30/12/2026 às 15h53 de Brasília. Se o canal expirou, solicite autorização antes de publicar de novo. Não confunda a prévia antiga da #89 com a grade. Use um perfil de teste. Confira áudio em repouso e ao arrastar entre células, resposta de Mudo, alcance dos cantos da frente, rotação durante o arraste, movimento da planta com a prateleira e persistência ao recarregar. Registre modelo, sistema, navegador e modo de tela. A CI não substitui o teste físico.
>
> Preserve a perspectiva de 20%, o piso de 28 × 24 células, os passos de 20 cm no piso e na parede e de 10 cm nos apoios. A migração gradual v5 foi autorizada. Só reposicione o que for movido explicitamente. Preserve o mapeamento legado de 240 × 180 e os saves v1–v4. Mantenha o áudio em 150 ms. Houve perdas entre células com carga simulada, e 300 ms não resolveram. Veja o diagnóstico no marco 43. Atualize o guia, o plano e este prompt a cada marco.

## Referências

- [Marco 45](docs/gameplay/room-art-handoff.md#placement-checkpoint-45) · [Entrada 48](docs/gameplay/home-portrait-plan.md#progress-log) · [Plano aprovado e sketches](docs/gameplay/home-decoration/README.md) · [Maquete offline](docs/gameplay/home-decoration/prototype.html)

- [Prévia da #92](https://cozy-home-b3df0--pr-92-uqahxuyh.web.app/) · [Identidade](https://cozy-home-b3df0--pr-92-uqahxuyh.web.app/build-info.json) · [Roteiro para celular](docs/gameplay/room-art-handoff.md#physical-phone-review)
- [#92](https://github.com/Creative-Capivara-Games/cozy-home/pull/92) · CI [52154132877](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/52154132877) · Firebase [52155416000](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/52155416000)
- [#90](https://github.com/Creative-Capivara-Games/cozy-home/pull/90) · CI da main [52153851352](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/52153851352) · Firebase [52155086698](https://github.com/Creative-Capivara-Games/cozy-home/actions/runs/52155086698)
- [Índice do handoff](docs/gameplay/room-art-handoff.md#handoff-index) · [Marco 44](docs/gameplay/room-art-handoff.md#placement-checkpoint-44) · [Diagnóstico](docs/gameplay/home-audio/README.md)
- [Capturas da interface implementada](experiments/home/ui-review/README.md) · [PR da interface #89](https://github.com/Creative-Capivara-Games/cozy-home/pull/89) · [PR de testes #88](https://github.com/Creative-Capivara-Games/cozy-home/pull/88)
- [Estudo aprovado e instruções para reproduzi-lo](experiments/home/ui-review/README.md) · [comparação](experiments/home/ui-review/overview.png) · [celular compacto](experiments/home/ui-review/compact.png)
- [Guia](docs/gameplay/room-art-handoff.md#checkpoints) · [plano](docs/gameplay/home-portrait-plan.md) · [issue #41](https://github.com/Creative-Capivara-Games/cozy-home/issues/41)
- Acompanhe a [versão em produção](https://cozy-home-b3df0.web.app/build-info.json). A interface nova e o posicionamento devem permanecer fora da produção até nova autorização. A limpeza automática da prévia da #86 falhou. O canal ainda respondeu com HTTP 200 em 21/12/2026 às 10h04 UTC. Veja os marcos 15 e 26.
