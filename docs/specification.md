# Sucuri specification

**English** · [Português (Brasil)](especificacao.md) · [Home](../README.md)

Machine learning in pure Bend. Bend checks the types and signatures in [`sucuri.bend`](../sucuri.bend).
This translation follows the [Portuguese specification](especificacao.md), the reference for behavior and test
criteria. **The functions are still unimplemented.**

## Scope

From table to prediction, the library covers samples, metrics, cross-validation, linear regression and binary
logistic regression. It also defines how to evaluate a trained agent. Trees, neural networks, agent training,
multiclass models, per-row weights and grouped or time-based splits are left for future contracts.

## Common interfaces

A Bend array has one owner. On success, `With(X, A)` returns the input data alongside the answer.
The data retains its dimensions, names, order and logical values. Environment and agent state may evolve
under E1–E5. `use` unpacks the pair for the continuation or exits with the error it received.

| Operation | Signature |
|---|---|
| Fit | `C -> Sample -> Res(With(Sample, M))` |
| Predict | `M -> Mat -> Res(With(Mat, Vec))` |
| Score | `Guess -> Res(With(Guess, F32))` |
| Environment | `U32 -> S`, `S -> A -> Step<S>` and `S -> With(S, O)` |
| Act | `M -> O -> With(M, A)` |

Configuration `C` may come from the command line. Model `M` may store weights in arrays that cannot be copied.
`cross` uses each model once and `act` returns its model. Arguments marked `~` are fixed at compile time.

Operations that can fail return `Res`. Library errors use code 22 and identify the operation, input and cause.
Messages count rows, columns and folds from 1. Internal indices start at 0. Reject invalid inputs without
silently correcting them.

## Precision and limits

Real values in the interface are `F32`. Formulas use the exact values of these already rounded inputs.
`Q(t)` rounds to the nearest `F32`, breaking ties toward the even significand and preserving subnormals.
Both zeros compare equal, including for ties and stratification. `σ` is the population standard deviation
with divisor `n`.

Reject a required real result outside the finite `F32` range. Small values may round to zero.
Overflow or underflow when squaring an intermediate value does not invalidate the mathematical result.
Rescale calculations as needed. Internal precision loss cannot justify returning zero, infinity, NaN or a
substitute score. The tolerances below are conformance criteria. The library need not compute them at runtime.

## Data

- **D1.** Record constructors are public. `vec`, `mat` and `sample` validate their inputs. Every public operation
  consuming these records checks the same invariants, including nested fields and values returned by external
  functions. This includes records built by hand. An operation may reuse a check on the same data within a call.
  - A valid `Array` is a perfect binary tree with 1 to `2^31` leaves. Check structure and capacity before indexing.
    A `Vec` uses the first `n` positions, with `1 ≤ n ≤ capacity`.
  - A `Mat` has positive dimensions and exactly `cols` distinct names. Before multiplication or access, check
    `rows ≤ ⌊capacity / cols⌋`. When creating a matrix use the limit of `2^31` cells in the same calculation.
    Check counts before converting them to `U32`. Cell `(i, j)` occupies `i × cols + j`.
  - All used values are finite. Unused positions may contain NaN and are ignored.
    In a `Sample`, the matrix row count must equal the target length.
- **D2.** Report the supplied shape and limit for dimension or capacity errors. For missing or nonfinite values,
  identify the column or vector and row, as in `column "Age", row 6: missing or not finite`.
- **D3.** `sample_of` and `features_of` read a valid Tamandua table in the requested column order.
  Reject empty lists, duplicate requests, missing or text columns and violations of D1–D2. For `sample_of`,
  the target must also exist, be numeric and stay out of the input features. Integers with magnitude above
  `2^24` may round. `put` requires as many rows as values and writes a numeric column. Replace an existing
  column of the same name in place or append a new one, following
  [Tamandua A3 in the pinned version](https://github.com/Marcux777/tamandua/blob/8ced41e4b192afd515f8f7877e77da082f0caa57/docs/especificacao.md#vetores).

## Metrics

`guess` requires valid vectors of equal length. Each metric checks the two arrays in `Guess` as vectors of
length `n` under D1, including records constructed directly by the caller.

- **M1.** `rmse` and `mae` compute root mean squared error and mean absolute error. Scale residuals so that
  the mean can be computed even when a single squared term exceeds the `F32` range.
- **M2.** `r2` computes `1 − Σ(y − p)² / Σ(y − mean(y))²`. Reject constant ground truth based on equality of
  the original values. Retain enough precision in the reference mean to center the data.
- **M3.** `accuracy` requires integer labels in both vectors and returns the fraction of correct predictions.
  `decide` maps finite scores to 1 when `p ≥ cut` and 0 otherwise. `accuracy_at` requires ground truth in {0, 1}
  and compares it with the result of `decide`. The threshold must be finite. Scores may lie outside [0, 1].
  Both accuracy functions count correct predictions exactly and return `Q(correct / n)`.
- **M4.** `log_loss` accepts ground truth in {0, 1}, including a single class. First reject predictions outside
  [0, 1]. Then clip each probability to `[2⁻²³, 1 − 2⁻²³]` and average `−ln(p)` for label 1 and `−ln(1 − p)`
  for label 0. Preserve the contribution of small probabilities, for instance with the equivalent of `−log1p(−p)`.
- **M5.** `auc` requires both classes 0 and 1 and accepts any finite score. For each positive–negative pair,
  count a win `V` if the positive score is higher and a tie `E` for equal scores. With `P` positives and
  `N` negatives return `Q((2V + E) / (2PN))`. Counts and products are exact integers of up to 64 bits, which
  fit in two `U32` values. Round the ratio once without converting its terms first.
- **M6.** Use compensated summation or equivalent precision for M1, M2 and M4. For real reference `r` and
  result `v` require `|v − r| ≤ 1e−6 × |r| + 2⁻¹⁴⁹` in M1 and M4 and `|v − r| ≤ 1e−6 × max(1, |r|)` in M2.
  RMSE, MAE and log loss are nonnegative. Zero errors give exactly zero RMSE and MAE.
  M3 and M5 require the specified rounding with no additional tolerance.

## Validation

- **V1.** `folds(k, seed, sample)` requires `2 ≤ k ≤ n` and returns `Folds` of kind `Plain`.
  Each row belongs to one fold. Fold sizes differ by at most 1.
- **V2.** `stratified` returns kind `Stratified`. In addition to V1, require at least `k` occurrences of each
  observed target value and distribute each value with counts differing by at most 1 across folds.
  Group by numeric equality without inferring the task. Constant targets and repeated fractional values may qualify.
- **V3.** The same seed and data give the same folds on any machine. Initialize sfc32 with
  `(a,b,c,t) = (0,seed,0,1)`. Emit `u = a + b + t` and simultaneously update the state to
  `(b XOR (b >> 9), 9c, rotl32(c,21) + u, t + 1)` using arithmetic modulo `2^32` and logical right shift.
  Discard 12 outputs. Assign one output to each row in original order. Sort by ascending unsigned output,
  breaking ties by original index. For `stratified`, follow this with a stable sort by ascending target.
  Assign zero-based position `i` to fold `i mod k`.
- **V4.** `Folds` assigns folds to positions. Callers reusing a split must preserve observation order.
  `cross` does not identify the source dataset. Before fitting, validate the sample, `n` against the row count,
  `k`, the capacity of `part` under D1, indices in `[0,k)` and V1 balance. For `Stratified` recheck V2 against
  the current target. Reproducing the V3 draw is unnecessary.
  For each fold in ascending order, fit on the other folds and predict only the held-out fold. Preserve relative
  row order in each subset. `Cross.marks` contains the `k` scores in fold order and `Cross.said` contains
  one prediction per row in its original position.
- **V5.** Check data returned by `fit`, `predict` and `mark` against D1, the `Guess` rules and the preservation
  requirement of `With`. Before calling `mark`, require `predict` to return a valid vector with one value per held-out row.
  The score must be finite. Stop at the first error, preserving the cause and reporting the stage and fold.
  Never return partial results. Stratification guarantees both classes for AUC when the target contains exactly
  0 and 1 and satisfies V2. With only one class, M5 still rejects the score.
- **V6.** `cross` evaluates the model. Earlier table preparation may have used held-out rows, for example
  when filling missing values with the global mean. This may bias the score. Per-fold preprocessing is left
  for a future contract.

## Linear models

For `z = b + Σ wⱼ xⱼ`, linear regression predicts `z` and logistic regression predicts
`sigmoid(z) = 1 / (1 + exp(−z))`. Apply input, rank, convergence and representation rules in that order.
The penalty is `λ`.

- **L1.** `linear` minimizes `Σ(y − z)² + λ Σwⱼ²`.
- **L2.** `logistic` requires exactly the two classes 0 and 1. It minimizes
  `Σ[max(z,0) − yz + ln(1 + exp(−|z|))] + (λ/2) Σwⱼ²`. Use the score without M4 clipping.
  For comparison with L2-regularized `LogisticRegression`, use `C = 1/λ` and an unpenalized intercept.
- **L3.** Do not penalize the intercept. Model weights use the original units. When dividing a column by
  `sⱼ = σ(xⱼ) > 0`, the penalty for its standardized coefficient becomes `λ/sⱼ²`.
  With positive penalty, remove constant columns before division and store zero weights for them.
  With zero penalty, a constant column depends on the intercept and L5 rejects it. After input and rank
  checks, linear regression with a constant target returns zero weights and predicts that constant exactly.
- **L4.** Require finite `λ` with `λ ≥ 0` for linear regression and `λ > 0` for logistic regression.
- **L5.** The rank decision follows a reference QR factorization on centered, standardized columns without
  the intercept. Sort by name in lexicographic Unicode code point order without normalization or further
  pivoting. Use this order for the rank decision. The interface preserves input order.
  - For column `j` with positive standard deviation, stack `√h (xⱼ − mean(xⱼ)) / sⱼ` above `(√λ / sⱼ) eⱼ`,
    where `eⱼ` is the corresponding identity column. Use `h = 1` for linear regression and `h = 1/4` for
    logistic regression (initial score zero). Call the resulting column `Aⱼ`.
  - The relative pivot `ρⱼ` is the residual norm after projecting `Aⱼ` onto the previous columns, divided
    by `‖Aⱼ‖₂`. This equals `|Rⱼⱼ| / ‖Aⱼ‖₂`. Assign `ρⱼ = 0` to unpenalized constant columns without dividing
    by zero. Columns removed by L3 stay out of the QR factorization.
  - Reject the first column in this order with `ρⱼ < 3e−6` and report its name. This is a conditioning
    threshold. Even a unique minimum can fall below it. If no columns remain, fit only the intercept.
- **L6.** For accepted fits where all relative pivots are at least `1e−4`, including intercept-only models,
  check accuracy on **each training row**. With `3e−6 ≤ min(ρⱼ) < 1e−4`, L5 allows a fitting attempt without
  this guarantee. L7 and L8 still apply.
  1. Compute the reference minimizer `(b*, w*)` of L1 or L2 in higher precision on the `F32` inputs.
     Let `pᵢ*` be its real prediction after applying the link.
  2. Build a representable reference model with centers `cⱼ = Q(mean(xⱼ))`, weights `uⱼ = Q(wⱼ*)`
     and base `a = Q(b* + Σ wⱼ* cⱼ)`. In higher precision compute
     `qᵢ = Q(link(a + Σ uⱼ (xᵢⱼ − cⱼ)))`. If any argument to `Q` exceeds the finite range, require
     rejection for a numeric limit. The reference is independent of the implementation’s returned parameters.
  3. For returned prediction `pᵢ`, require `|pᵢ − pᵢ*| ≤ |qᵢ − pᵢ*| + ε`.
     Use `ε = 1e−5 × σ(y)` for linear regression and `ε = 1e−5` for logistic regression. Report the total error
     and representation component `|qᵢ − pᵢ*|` separately. Predictions must also satisfy L8.
- **L7.** Solve the quadratic problem in L1 directly before rounding linear regression parameters.
  Start logistic regression with zero intercept and weights. Let `F` be the current penalized sum in L2
  and `Δ = −gᵀd/2` the predicted reduction for a full Newton step `d`, with gradient `g` of that same objective.
  Accept convergence when `F = 0` or `0 ≤ Δ ≤ 1e−12 × F`. Compare on a common scale to preserve small ratios.
  Meeting a stopping criterion does not waive L6.
  - Otherwise try the full step and up to 24 halvings, accepting the first strict decrease in `F`.
    Reject for stagnation if none occurs. Recheck convergence after every accepted step, including the hundredth.
    Reject for the iteration limit if convergence has not occurred after 100 steps.
  - Both models must reject identified numerical failures such as a final parameter outside the finite range.
    For logistic regression, reject a non-descent direction outside convergence. Never return a partial or
    nonfinite model. Perfect separation alone is no reason to reject and does not override L4–L7.
    Required success cases appear below.
- **L8.** `predict` validates the matrix and model, including hand-built models. Require finite base, centers
  and weights and exactly one term per column with the same names in the same order. Evaluate the link stably.
  A large intermediate exponential does not invalidate a finite probability. Reject outputs outside the finite
  range. For the real prediction `r` **of the stored model**, require absolute error at most
  `1e−6 × |r| + 2⁻¹⁴⁹` for linear regression and `1e−6` for logistic regression, with probabilities always in [0, 1].
- **L9.** `Linear` is reusable. `Identity` denotes linear regression and `Logit` denotes logistic regression.
  The stored score is `base + Σ weightⱼ (xⱼ − centerⱼ)`. The intercept in original units is
  `base − Σ weightⱼ centerⱼ`. Store the centers from L6 and restore the original term order, including zero weights.

## Environments

- **E1.** `reset(seed)` gives the initial state. `step(state, action)` gives the next state, reward and
  status. `view(state)` returns the state and observation. The agent receives only the observation.
- **E2.** All environment randomness comes from the state, initially from the seed. The same seed and actions
  produce the same episode.
- **E3.** `Over` means termination under the environment rules. `Cut` means a step limit interrupted an episode
  that could continue. If both happen together, `Over` takes precedence. When comparing with Gymnasium,
  map `terminated` to `Over` even if `truncated` is true. Only `truncated` gives `Cut`. Both false give `Going`.
- **E4.** `play` evaluates an agent without training it. Return reward sums in episode order, including each
  final reward exactly once. End an episode on `Over`, `Cut` or after `limit` steps. The external limit in
  `play` only interrupts episodes still in progress. Reject zero episodes, a zero limit, a nonfinite reward
  or a final sum outside the finite range. Report the episode and step when applicable.
- **E5.** Each episode uses the next output from the V3 generator, initialized once with the given seed
  and 12 discarded outputs. `act` receives the observation without a reward, status or start signal.
  Agent state carries over between episodes. Episode-specific memory is left for the first training algorithm.

## Proposed method for linear models

The proposed method solves linear regression and the Newton steps of logistic regression using QR on blocks
of 64 rows merged in pairs. A C prototype with ten columns and a noise-free target gave an error near `1e−7`.
The `XᵀX` computation failed when one column differed from a combination of two others by one thousandth
of its standard deviation. Row-by-row QR lost accuracy at one million rows. These trials do not verify L6
or L7 convergence in Bend.

## Verification plan

Today `make check` checks types and signatures. The tests below are requirements for future implementations.
Run Python comparisons in the container. Quantize inputs to `F32` once and promote the same values for the
reference. Start with double precision and increase precision whenever cancellation, extremes, rounding ties
or proximity to a threshold might change the verdict. Use integers or exact ratios where possible.
If the reference cannot decide a case, record it as unresolved and leave the test unapproved.

The mathematical reference determines correctness. Record compatibility with scikit-learn separately,
including version, types, parameters and differences. For M4, explicitly apply the `F32` bounds in the
reference and pass `labels=[0,1]` for a single class. Constant ground truth is an error under M2.
Unpenalized linear regression rejects dependent columns instead of choosing a minimum-norm solution.
Logistic regression requires positive regularization.

### Acceptance and regression cases

- **Data and boundaries.** Use capacities larger than the logical length, NaN padding and lengths that are
  not powers of two. Reject directly constructed records with zero length, irregular trees, a 7 × 9 matrix
  in one cell, dimensions 65536 × 65536 and repeated names. Check round trips with Tamandua, including
  replacement and append. For each rejection check the cause, applicable location and code 22.
- **Metrics.** Include randomized cases with ties and the following expectations on quantized inputs.
  - For `y = [16777216,16777218]` with both predictions equal to 16777216, R² is −1.
    For `y = [−a,a]` with zero predictions, RMSE is `a` and R² is zero for `a = Q(1e20)` and `a = Q(1e−30)`.
  - For M3 test equality at the threshold, scores outside [0, 1] and rejection of label 2 in `accuracy_at`.
    For M4 check `y = [0,1]` and `p = [9 × 2⁻²⁵,1]` against the stable formula, plus a single class and clipping at both ends.
  - For M5 test more than `2^32` pairs and a case with 4097 rows per class, one win and no ties.
    Require `Q(1 / 16785409)`. Use 4096 zeros and one 0.5 for positives and one 0.25 and 4096 ones for negatives.
- **Validation.** Compare V3 with a second implementation and check V1–V2. Test a constant target with AUC,
  repeated fractional values, a changed target that invalidates balance, an out-of-range fold, a short prediction
  vector, modified returned data and a nonfinite score. Check the stage where processing stops and the output order.
- **Models.** Check L5–L8 against an independent reference with noise, large means, different scales, nearly
  duplicate columns and penalties from `1e−6` to `1e4`. Also compare `diabetes` and `breast_cancer` with
  converged `Ridge` and `LogisticRegression`. Incorrect rejection also fails the following tests.
  - For L5 permute columns and require the same decision and the same rejected name. Test constant columns
    with and without a penalty and both sides of the thresholds. For logistic regression with `λ = Q(1e−6)`
    and `y = [0,1]`, a single column `[−1,1]` must yield a model. Two copies of `[−10000,10000]` must be
    rejected by the second pivot, near `2e−7`.
  - For unpenalized linear regression use `x = [−1,−1,1,1]` and `y = [16777216,16777218,16777216,16777218]`.
    Require success. The ideal prediction is 16777217 and the representation allowance is 1.
  - With the same `x`, use `v = [−1,1,−1,1]`, columns `x` and `x + 2⁻¹³ v` and target `v + 2⁻¹² x`.
    Require success without a penalty. The ideal weights are `−8192 + 2⁻¹²` and `8192`.
    The representation allowance is `2⁻¹²` per row even with a target close to ±1.
  - Check step and halving limits, column order in `predict`, invalid terms and extreme logistic scores.
    Include nearly and perfectly separable classes admitted by L5.
- **Environments.** Compare a test implementation of CartPole with Gymnasium from the same state and action
  at every step. Require absolute error at most `1e−5` per component, equal rewards and matching status under E3.
  Exclude states within `1e−4` of a rule boundary from the numeric comparison. Separately test all four
  termination flag combinations, the external limit, the final reward and the E5 seed sequence.
