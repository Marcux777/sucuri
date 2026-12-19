# sucuri

**English** · [Português (Brasil)](README.pt-BR.md)

Machine learning in pure [Bend 2](https://github.com/bendlang/bend). Sucuri takes its name from the
Brazilian word for anaconda, a nod to Python.

**Contracts only.** Bend checks the types and signatures of 23 functions. The algorithms still need implementations.
You can review the [public API](sucuri.bend), try the checks below or propose a test case in the
[specification](docs/specification.md).

## Check the contracts

Use Git and Docker Compose. The clone command includes [Tamandua](https://github.com/Marcux777/tamandua),
the table library used by Sucuri. The container includes Bend 2.0.40.

```sh
git clone --recurse-submodules https://github.com/Marcux777/sucuri.git
cd sucuri
docker compose up -d dev
docker compose exec dev make check
```

```text
ok   sucuri.bend: 23 contracts, all open
```

“All open” means the declarations passed the check and all 23 function bodies are still pending.
If you already cloned without submodules, run `git submodule update --init --recursive` from the repository root.

## Read a contract

The `auc` declaration in [`sucuri.bend`](sucuri.bend) describes its input and result.

```bend
law auc:
  for g: Guess
  Res(With(Guess, F32))
```

On success, the caller gets the original observations and predictions back alongside an `F32` score.
Rule **M5** in the [specification](docs/specification.md) says how to compute it.
For instance, if a positive and a negative example both score 0.7, the pair counts as half a win.
A dataset with only one class must return an error.

A module that imports `sucuri.bend` as `K` can supply `def K.auc(g): ...`.
Bend checks the signature. Behavioral tests will check the tie and the error case.

## Scope

| Area | Contracts |
|---|---|
| Data | Validated matrices, vectors and samples, plus conversion to and from Tamandua tables |
| Metrics | RMSE, MAE, R², accuracy, log loss and AUC |
| Validation | Plain and stratified k-fold splits and cross-validation for any model |
| Linear models | Linear and binary logistic regression with regularization |
| Reinforcement learning | Environment and trained agent interfaces, plus evaluation |

Data, metrics and validation come first, followed by linear and logistic regression.
Trees, neural networks and agents will each get their own contracts before implementation.

## Contributing

We welcome [issues](https://github.com/Marcux777/sucuri/issues) and pull requests in English or Brazilian Portuguese.
A useful first contribution is a small input that exposes an ambiguity or contradicts a rule.
See [how to contribute](CONTRIBUTING.md#english) for an example.

## License

[MIT](LICENSE).
