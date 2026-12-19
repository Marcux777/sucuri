# sucuri

[English](README.md) · **Português (Brasil)**

Aprendizado de máquina em [Bend 2](https://github.com/bendlang/bend) puro.
O nome vem da sucuri, a maior serpente do Brasil, em um aceno ao Python.

**Fase de contratos.** O Bend confere os tipos e as assinaturas de 23 funções. Os algoritmos ainda aguardam
implementação. Você já pode revisar a [API pública](sucuri.bend), rodar a verificação abaixo ou propor
um caso de teste para a [especificação](docs/especificacao.md).

## Conferir os contratos

Use Git e Docker Compose. O comando de clonagem inclui o [Tamanduá](https://github.com/Marcux777/tamandua),
a biblioteca de tabelas usada pela Sucuri. O contêiner inclui o Bend 2.0.40.

```sh
git clone --recurse-submodules https://github.com/Marcux777/sucuri.git
cd sucuri
docker compose up -d dev
docker compose exec dev make check
```

```text
ok   sucuri.bend: 23 contracts, all open
```

A mensagem “all open” indica que as declarações passaram na verificação e que as 23 funções continuam sem corpo.
Se você já clonou sem os submódulos, rode `git submodule update --init --recursive` na raiz do repositório.

## Ler um contrato

A declaração de `auc` em [`sucuri.bend`](sucuri.bend) descreve a entrada e o resultado.

```bend
law auc:
  for g: Guess
  Res(With(Guess, F32))
```

Em caso de sucesso, quem chamou a função recebe de volta as observações e previsões originais junto com a nota
em `F32`. A regra **M5** da [especificação](docs/especificacao.md) define o cálculo.
Por exemplo, se uma observação positiva e uma negativa recebem a mesma previsão de 0,7, o par vale meia vitória.
Se os dados contiverem uma única classe, a função deve devolver um erro.

Um módulo que importa `sucuri.bend` como `K` pode fornecer `def K.auc(g): ...`.
O Bend confere a assinatura. Os testes de comportamento vão conferir o empate e o caso de erro.

## Escopo

| Área | Contratos |
|---|---|
| Dados | Matrizes, vetores e amostras validados, com conversão de e para tabelas do Tamanduá |
| Métricas | RMSE, MAE, R², acurácia, log loss e AUC |
| Validação | Divisão em k partes, com ou sem estratificação, e validação cruzada de qualquer modelo |
| Modelos lineares | Regressão linear e logística binária com regularização |
| Aprendizado por reforço | Interfaces de ambiente e agente treinado, além da avaliação |

A implementação começa por dados, métricas e validação, seguida das regressões linear e logística.
Árvores, redes neurais e agentes terão seus próprios contratos antes da implementação.

## Como contribuir

Aceitamos [issues](https://github.com/Marcux777/sucuri/issues) e pull requests em português ou inglês.
Uma boa primeira contribuição é uma entrada pequena que revele uma ambiguidade ou contradiga uma regra.
Veja um exemplo no [guia de contribuição](CONTRIBUTING.md#pt-br).

## Licença

[MIT](LICENSE).
