# Contributing to Sucuri · Como contribuir

[English](#english) · [Português (Brasil)](#pt-br)

## English

Use English or Brazilian Portuguese for [issues](https://github.com/Marcux777/sucuri/issues), pull requests and reviews.
You can start with a question, a translation fix or a small example. Use synthetic data and remove private details.

**Review a contract.** Include the rule ID, a small input, the expected result or error and why it matters.
For **M5**, try `truth = [0, 1]` and `scores = [0.7, 0.7]`. Both scores tie, so AUC should be 0.5.
A single-class input should fail. You can propose a case before any code exists.

**Propose a change.** Check the [specification](docs/specification.md) and [Bend declarations](sucuri.bend)
together. Explain how the change affects callers. Follow the [setup instructions](README.md) and run
`docker compose exec dev make check` if you change a declaration. This checks types and open contracts only.

For documentation changes, check links and examples. Keep rule IDs consistent across languages.
If you can only update one translation, mention it in the pull request so someone can help.

## PT-BR

Use português ou inglês em [issues](https://github.com/Marcux777/sucuri/issues), pull requests e revisões.
Você pode começar com uma dúvida, um ajuste de tradução ou um exemplo pequeno. Use dados fictícios e remova informações privadas.

**Revise um contrato.** Inclua o código da regra, uma entrada pequena, o resultado ou erro esperado e sua justificativa.
Em **M5**, experimente `truth = [0, 1]` e `scores = [0.7, 0.7]`. As duas previsões empatam, então a AUC deve ser 0,5.
Uma entrada com uma única classe deve gerar erro. Você pode propor um caso antes de existir código.

**Proponha uma mudança.** Confira a [especificação](docs/especificacao.md) e as [declarações em Bend](sucuri.bend)
em conjunto. Explique como a mudança afeta quem chama a função. Siga as [instruções de preparação](README.pt-BR.md)
e rode `docker compose exec dev make check` se alterar uma declaração. A verificação cobre tipos e contratos em aberto.

Para mudanças na documentação, confira links e exemplos. Mantenha os códigos das regras iguais nos dois idiomas.
Se conseguir atualizar só uma versão, avise no pull request para que outra pessoa possa ajudar.
