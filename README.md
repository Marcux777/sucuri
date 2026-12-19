# sucuri

Aprendizado de máquina em [Bend 2](https://bend-lang.com) puro. O nome é da maior serpente do Brasil, um aceno ao Python.

**Estado: só os contratos.** Os tipos e as assinaturas estão definidos e conferidos pelo Bend, e o comportamento de cada
função está escrito. Nada está implementado ainda.

| Parte | Contratos |
|---|---|
| Dados | matriz, vetor e amostra conferidos; ida e volta com o [tamandua](https://github.com/Marcux777/tamandua) |
| Métricas | RMSE, MAE, R², acurácia, log loss, AUC |
| Validação | k partes, estratificadas ou não, e validação cruzada de qualquer modelo |
| Modelos lineares | regressão linear e logística, com penalidade |
| Aprendizado por reforço | a forma de um ambiente e de um agente já treinado, e a função que o avalia |

- [`sucuri.bend`](sucuri.bend): os tipos e as assinaturas.
- [`docs/especificacao.md`](docs/especificacao.md): o que cada função faz, o que recusa e como será testada.

## Como um contrato funciona

Cada função é uma `law` sem corpo, que diz o que entra e o que sai:

```python
law auc:
  for g: Guess
  Res(With(Guess, F32))
```

Um módulo a implementa com `def K.auc(g): ...`, sendo `K` o nome dado a `sucuri.bend` no `import`. O Bend recusa uma
implementação com outros tipos. Ele não confere o comportamento: isso é dos testes descritos na especificação.

## Conferir

O Bend (2.0.40) fica no contêiner; nada é instalado na máquina.

```sh
git clone --recurse-submodules https://github.com/Marcux777/sucuri && cd sucuri
docker compose up -d dev
docker compose exec dev make check
```

## Próximos passos

Implementar dados, métricas e validação; depois a regressão linear e a logística. Árvores, redes neurais e agentes vêm em
seguida, cada um com o seu contrato antes do código.

## Problemas e ideias

Abra uma [issue](https://github.com/Marcux777/sucuri/issues), em português ou inglês. Agora é a melhor hora para discutir
um contrato, porque mudar ainda é barato.

## Licença

[MIT](LICENSE).
