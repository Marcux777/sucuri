# sucuri: machine learning in pure Bend. This file is the contract: every type and function of the public interface,
# each function as a law that is still open. What each one must do is in docs/especificacao.md, under the code given
# here (D1, M3...). A module fills a law in with `def K.auc(g): ...`, K being this file, and Bend checks it.
import Base
import ./deps/tamandua/tamandua.bend as T

# ---- answers ----

# what can go wrong comes with a message and the exit code, 22; IO.pass and IO.try of Base open it
def Res(-A: Type) -> Type:
  Result<&1, &1, U32 & String, A>

# on success, the same logical data in the same order, alongside the answer
def With(-X: Type, -A: Type) -> Type:
  X & A

# goes on with the data and the answer, or ends the program with the message
law use:
  for -X: Type
  for -A: Type
  for -B: Type
  for r: Res(With(X, A))
  for f: X -> A -> IO(B)
  IO(B)

# ---- data (D1 to D3) ----

# Lists of their own types: a List used twice makes every List of the program slower, those that read a CSV among them.
type Names is Data:
  Last{}
  Name{text: String, rest: Names}

type Nums is Data:
  End{}
  Num{x: F32, rest: Nums}

# D1: constructors are public. Every consumer checks shape, capacity and the finite logical prefix.
# 1 <= n <= capacity <= 2^31. Padding is ignored.
type Vec is Type:
  Vec{n: U32, cells: Array<F32>}

# Distinct names, one per column. Check rows <= capacity / cols before indexing i * cols + j.
type Mat is Type:
  Mat{names: Names, rows: U32, cols: U32, cells: Array<F32>}

type Sample is Type:
  Sample{x: Mat, y: Vec}

# D1, D2: checked construction. A Sample has x.rows == y.n. The name is for diagnostics.
law vec:
  for name: String
  for n: U32
  for cells: Array<F32>
  Res(Vec)

law mat:
  for names: List<&2, String>
  for rows: U32
  for cells: Array<F32>
  Res(Mat)

law sample:
  for x: Mat
  for y: Vec
  Res(Sample)

# D3: from a table of tamandua, and back to it
law sample_of:
  for columns: List<&2, String>
  for target: String
  for t: T.Table()
  Res(With(T.Table(), Sample))

law features_of:
  for columns: List<&2, String>
  for t: T.Table()
  Res(With(T.Table(), Mat))

# D3: replace in place by name or append, as in tamandua A3
law put:
  for name: String
  for v: Vec
  for t: T.Table()
  Res(T.Table())

# ---- marks (M1 to M6) ----

# M1-M6: validate both prefixes as Vecs of length n, even for a directly constructed Guess.
# Numeric tolerances apply to the mathematical result on the given F32 inputs.
type Guess is Type:
  Guess{n: U32, truth: Array<F32>, said: Array<F32>}

law guess:
  for truth: Vec
  for said: Vec
  Res(Guess)

law rmse:
  for g: Guess
  Res(With(Guess, F32))

law mae:
  for g: Guess
  Res(With(Guess, F32))

law r2:
  for g: Guess
  Res(With(Guess, F32))

# M3: integer labels. Round the exact fraction once, as for M5.
law accuracy:
  for g: Guess
  Res(With(Guess, F32))

# M3: binary truth, finite scores and cut. Ties go to class 1.
law accuracy_at:
  for cut: F32
  for g: Guess
  Res(With(Guess, F32))

# M4: check probabilities before clipping. Either class may be absent.
law log_loss:
  for g: Guess
  Res(With(Guess, F32))

# M5: both classes required. Count half-wins exactly and round only the final ratio.
law auc:
  for g: Guess
  Res(With(Guess, F32))

law decide:
  for cut: F32
  for v: Vec
  Res(Vec)

# ---- validation (V1 to V6) ----

# V1, V2: which balance conditions cross must check against the current sample
type FoldKind is Data:
  Plain{}
  Stratified{}

# V4: positional, not an identity for a dataset. Row i belongs to part[i] in 0..k-1.
type Folds is Type:
  Folds{kind: FoldKind, k: U32, n: U32, part: Array<U32>}

law folds:
  for k: U32
  for seed: U32
  for s: Sample
  Res(With(Sample, Folds))

law stratified:
  for k: U32
  for seed: U32
  for s: Sample
  Res(With(Sample, Folds))

# One finite mark per part in part order. One held-out prediction per row in original order.
type Cross is Type:
  Cross{marks: Nums, said: Vec}

# V4, V5: check Folds before fit, validate callback returns, including prediction length.
# On the first error report the part and stage. No partial Cross.
law cross:
  for ~C: Data
  for ~M: Type
  for ~fit: C -> Sample -> Res(With(Sample, M))
  for ~predict: M -> Mat -> Res(With(Mat, Vec))
  for ~mark: Guess -> Res(With(Guess, F32))
  for +config: C
  for f: Folds
  for s: Sample
  Res(With(Sample, Cross))

# ---- linear models (L1 to L9) ----

type Link is Data:
  Identity{}
  Logit{}

# L6, L9: base + sum of weight * (x - center). One finite term per original column, in input order.
type Terms is Data:
  Flat{}
  Term{name: String, center: F32, weight: F32, rest: Terms}

type Linear is Data:
  Linear{link: Link, base: F32, terms: Terms}

# L3-L7: check penalty and rank before fitting. Stored F32 parameters contribute to the error budget.
law linear:
  for penalty: F32
  for s: Sample
  Res(With(Sample, Linear))

# Both classes and a positive penalty are required. Separation does not override L5 or L7.
law logistic:
  for penalty: F32
  for s: Sample
  Res(With(Sample, Linear))

# L8: validate the model and the ordered schema before evaluating the link.
law predict:
  for m: Linear
  for x: Mat
  Res(With(Mat, Vec))

# ---- environments (E1 to E5) ----

# E3: Over takes precedence when termination and a time limit coincide.
type Ending is Data:
  Going{}
  Over{}  # by the rules of the environment
  Cut{}   # by a limit of steps: what would come next still has a value

type Step<-S: Type> is Type:
  Step{state: S, reward: F32, ending: Ending}

# E4: the sum of the rewards of each episode, for any environment, given as reset, step and view, and any agent that is
# already trained
law play:
  for ~S: Type
  for ~O: Data
  for ~A: Data
  for ~M: Type
  for ~reset: U32 -> S
  for ~step: S -> A -> Step<S>
  for ~view: S -> With(S, O)
  for ~act: M -> O -> With(M, A)
  for m: M
  for episodes: U32
  for limit: U32
  for seed: U32
  Res(With(M, Nums))
