# Especificação da sucuri

[English](specification.md) · **Português (Brasil)** · [Início](../README.pt-BR.md)

Aprendizado de máquina em Bend puro. O Bend confere os tipos e as assinaturas de
[`sucuri.bend`](../sucuri.bend). Este documento define o comportamento e os critérios de teste.
**As funções continuam sem implementação.**

## Escopo

Da tabela à previsão, a biblioteca cobre amostras, métricas, validação cruzada, regressão linear e regressão
logística binária. Também define como avaliar um agente já treinado. Árvores, redes neurais, treino de agentes,
modelos multiclasse, pesos por linha e partes por grupo ou tempo ficam para contratos futuros.

## Formas comuns

Um vetor em Bend tem um dono só. Em caso de sucesso, `With(X, A)` devolve os dados de entrada com a resposta.
Os dados mantêm dimensões, nomes, ordem e valores lógicos. O estado do ambiente e o do agente em E1–E5 podem
evoluir. `use` abre o par para a continuação ou encerra o programa com o erro recebido.

| Operação | Assinatura |
|---|---|
| Treinar | `C -> Sample -> Res(With(Sample, M))` |
| Prever | `M -> Mat -> Res(With(Mat, Vec))` |
| Dar nota | `Guess -> Res(With(Guess, F32))` |
| Ambiente | `U32 -> S`, `S -> A -> Step<S>` e `S -> With(S, O)` |
| Agir | `M -> O -> With(M, A)` |

A configuração `C` pode vir da linha de comando. O modelo `M` pode ter pesos em vetores que não se copiam.
`cross` usa cada modelo uma vez e `act` devolve o seu. Os argumentos `~` são fixados na compilação.

As operações que podem falhar devolvem `Res`. O erro da biblioteca tem código 22 e identifica a operação, o dado
e a causa. Mensagens contam linhas, colunas e partes a partir de 1. Índices internos começam em 0. A biblioteca
recusa entradas inválidas sem consertá-las em silêncio.

## Precisão e limites

Os valores reais da interface são `F32`. As fórmulas usam o valor exato dessas entradas já arredondadas.
`Q(t)` denota arredondamento para o `F32` mais próximo, com desempate pelo significando par e subnormais
preservados. Os dois zeros são iguais nas comparações, inclusive em empates e na estratificação.
`σ` é o desvio padrão populacional, com divisor `n`.

Um resultado real exigido fora da faixa finita de `F32` é erro. Valores pequenos podem arredondar a zero.
Um intermediário que transborda ou se perde ao elevar ao quadrado não torna o resultado matemático inválido.
Reescalar os cálculos quando necessário. Uma perda de precisão interna não autoriza devolver zero, infinito,
NaN ou uma nota substituta. As tolerâncias abaixo são critérios de conformidade, não cálculos extras exigidos
da biblioteca em tempo de execução.

## Dados

- **D1.** Os construtores de registros são públicos. `vec`, `mat` e `sample` validam suas entradas, e toda operação
  pública que consome esses registros confere os mesmos invariantes, inclusive nos campos internos e nos retornos
  externos. A verificação vale também para registros montados à mão. Uma operação pode aproveitar uma validação
  já feita sobre os mesmos dados dentro da própria chamada.
  - Um `Array` válido é uma árvore binária perfeita com capacidade de 1 a `2^31` folhas. Verificar a estrutura e
    a capacidade antes de indexar. Um `Vec` usa as primeiras `n` posições, com `1 ≤ n ≤ capacidade`.
  - Uma `Mat` tem dimensões positivas e exatamente `cols` nomes distintos. Antes de qualquer produto ou acesso,
    conferir `rows ≤ ⌊capacidade / cols⌋`. Para criar a matriz, usar o teto de `2^31` células na mesma conta.
    Conferir as contagens antes de convertê-las para `U32`. A célula `(i, j)` ocupa `i × cols + j`.
  - Os valores usados são finitos. As posições excedentes podem conter até NaN e não entram no cálculo.
    Em `Sample`, o número de linhas da matriz é igual ao comprimento do alvo.
- **D2.** Uma falha de dimensão ou capacidade identifica a forma recebida e o limite. Um valor faltante ou
  não finito identifica a coluna ou o vetor e a linha, como em `column "Age", row 6: missing or not finite`.
- **D3.** `sample_of` e `features_of` leem uma tabela válida do tamandua na ordem das colunas pedidas.
  Recusam lista vazia, repetição, coluna ausente ou de texto e violações de D1–D2. Em `sample_of`, o alvo
  também deve ser numérico, existir e ficar fora das entradas. Inteiros acima de `2^24` em módulo podem sofrer
  arredondamento. `put` exige tantas linhas quanto valores e grava uma coluna numérica. Substitui a de mesmo
  nome na posição original ou acrescenta a nova no fim, conforme [A3 do tamandua](https://github.com/Marcux777/tamandua/blob/8ced41e4b192afd515f8f7877e77da082f0caa57/docs/especificacao.md#vetores).

## Métricas

`guess` exige vetores válidos de mesmo comprimento. Cada métrica confere os dois arrays de `Guess` como
vetores de comprimento `n` segundo D1, inclusive quando o registro veio diretamente do usuário.

- **M1.** `rmse` e `mae` calculam a raiz do erro quadrático médio e o erro absoluto médio. A escala dos resíduos
  deve permitir calcular a média mesmo quando um quadrado isolado não cabe em `F32`.
- **M2.** `r2` calcula `1 − Σ(y − p)² / Σ(y − média(y))²`. Recusa verdade constante, determinada pela igualdade
  dos valores originais. A média de referência mantém a precisão necessária para centralizar os dados.
- **M3.** `accuracy` exige rótulos inteiros nos dois vetores e devolve a fração de acertos. `decide` converte
  escores finitos em 1 quando `p ≥ corte` e em 0 nos demais casos. `accuracy_at` exige verdade em {0, 1} e
  compara com o resultado de `decide`. O corte é finito e o escore pode estar fora de [0, 1]. Ambas as
  acurácias contam os acertos exatamente e devolvem `Q(acertos / n)`.
- **M4.** `log_loss` aceita verdade em {0, 1}, inclusive uma classe só. Primeiro recusa previsões fora de [0, 1].
  Depois limita cada probabilidade a `[2⁻²³, 1 − 2⁻²³]` e calcula a média de `−ln(p)` para 1 e `−ln(1 − p)`
  para 0. Preservar a contribuição de probabilidades pequenas, por exemplo com o equivalente a `−log1p(−p)`.
- **M5.** `auc` exige as duas classes 0 e 1 e admite qualquer escore finito. Para cada par positivo–negativo,
  contar uma vitória `V` se o positivo tiver escore maior e um empate `E` se forem iguais. Com `P` positivos
  e `N` negativos, devolver `Q((2V + E) / (2PN))`. As contagens e os produtos são inteiros exatos de até
  64 bits, representáveis por dois `U32`. Arredondar a razão uma única vez, sem converter os termos antes.
- **M6.** Nas métricas M1, M2 e M4, usar somas compensadas ou de precisão equivalente. Para referência real
  `r` e resultado `v`, exigir `|v − r| ≤ 1e−6 × |r| + 2⁻¹⁴⁹` em M1 e M4, e `|v − r| ≤ 1e−6 × max(1, |r|)`
  em M2. RMSE, MAE e log loss são não negativas. Erros nulos dão RMSE e MAE exatamente zero.
  M3 e M5 exigem o arredondamento especificado, sem tolerância adicional.

## Validação

- **V1.** `folds(k, semente, amostra)` exige `2 ≤ k ≤ n` e devolve `Folds` de tipo `Plain`. Cada linha pertence
  a uma parte e os tamanhos diferem em no máximo 1.
- **V2.** `stratified` devolve o tipo `Stratified`. Além de V1, exige ao menos `k` ocorrências de cada valor
  observado do alvo e distribui cada valor com diferença máxima de 1 entre partes. O agrupamento usa igualdade
  numérica, sem inferir a tarefa. Um alvo constante ou valores fracionários repetidos podem satisfazer a regra.
- **V3.** A mesma semente e os mesmos dados dão as mesmas partes em qualquer máquina. No sfc32, começar com
  `(a,b,c,t) = (0,semente,0,1)`. Emitir `u = a + b + t` e atualizar simultaneamente para
  `(b XOR (b >> 9), 9c, rotl32(c,21) + u, t + 1)`, com aritmética módulo `2^32` e deslocamento lógico.
  Descartar 12 saídas. Atribuir uma saída por linha na ordem original. Ordenar pelo inteiro sem sinal crescente,
  desempatando pelo índice original. Em `stratified`, ordenar depois de forma estável pelo alvo crescente.
  A posição `i`, a partir de 0, vai para a parte `i mod k`.
- **V4.** `Folds` associa partes a posições. Quem reutiliza uma divisão deve preservar a ordem das observações.
  `cross` não identifica o conjunto de origem. Antes do primeiro treino, confere a amostra, `n` igual ao total
  de linhas, `k`, capacidade de `part` segundo D1, índices em `[0,k)` e equilíbrio V1. Se o tipo for
  `Stratified`, reconfere V2 com o alvo atual. Não exige reproduzir o sorteio de V3.
  Para cada parte em ordem crescente, treina nas demais e prevê somente a parte retida, preservando a ordem
  relativa das linhas em cada subconjunto. `Cross.marks` traz as `k` notas nessa ordem e `Cross.said` uma
  previsão por linha na posição original.
- **V5.** Conferir os dados devolvidos por `fit`, `predict` e `mark` segundo D1, as regras de `Guess` e a
  preservação de `With`. Exigir de `predict` um vetor válido com exatamente uma previsão por linha retida, antes
  de chamar `mark`. A nota deve ser finita. No primeiro erro, preservar a causa e indicar a etapa e a parte,
  sem resultado parcial. A estratificação garante ambas as classes para AUC se o alvo contém exatamente 0 e 1
  e satisfaz V2. Com uma única classe, M5 continua recusando a nota.
- **V6.** `cross` avalia o modelo. O preparo anterior da tabela pode ter usado as linhas retidas, por exemplo
  no preenchimento pela média global. Isso pode enviesar a nota. O preparo por parte fica para outro contrato.

## Modelos lineares

Com `z = b + Σ wⱼ xⱼ`, a previsão da linear é `z` e a da logística é `sigmoide(z) = 1 / (1 + exp(−z))`.
As regras de entrada, posto, convergência e representação valem nesta ordem. A penalidade é `λ`.

- **L1.** `linear` ajusta o mínimo de `Σ(y − z)² + λ Σwⱼ²`.
- **L2.** `logistic` exige exatamente as duas classes 0 e 1. Minimiza
  `Σ[max(z,0) − yz + ln(1 + exp(−|z|))] + (λ/2) Σwⱼ²`. A perda usa o escore sem o recorte de M4.
  Para comparação com `LogisticRegression` de penalidade L2, usar `C = 1/λ` e intercepto livre.
- **L3.** O intercepto fica fora da penalidade. Os pesos do modelo usam as unidades originais. Se uma coluna
  for dividida por `sⱼ = σ(xⱼ) > 0`, a penalidade de seu coeficiente padronizado passa a `λ/sⱼ²`.
  Com penalidade positiva, retirar as colunas constantes antes da divisão e guardar peso zero para elas.
  Sem penalidade, uma coluna constante é dependente do intercepto e L5 a recusa. Após as verificações de
  entrada e posto, a linear com alvo constante devolve pesos zero e prevê exatamente essa constante.
- **L4.** Exigir `λ` finito, com `λ ≥ 0` na linear e `λ > 0` na logística.
- **L5.** A decisão de posto segue uma QR de referência nas colunas centradas e padronizadas, sem o intercepto.
  Ordenar as colunas por nome em ordem lexicográfica de pontos de código Unicode, sem normalização e sem
  pivotamento adicional. Essa ordem serve à decisão de posto. A interface preserva a ordem de entrada.
  - Para a coluna `j` de desvio positivo, empilhar `√h (xⱼ − média(xⱼ)) / sⱼ` e `(√λ / sⱼ) eⱼ`,
    onde `eⱼ` é a coluna correspondente da identidade. Usar `h = 1` na linear e `h = 1/4` na logística
    (escore inicial zero). Chamar a coluna resultante de `Aⱼ`.
  - O pivô relativo `ρⱼ` é a norma do resíduo após projetar `Aⱼ` sobre as colunas anteriores, dividida
    por `‖Aⱼ‖₂`. Equivale a `|Rⱼⱼ| / ‖Aⱼ‖₂`. Atribuir `ρⱼ = 0` às constantes sem penalidade, sem dividir
    por zero. As constantes retiradas por L3 não entram na QR.
  - Recusar pelo nome a primeira coluna nessa ordem com `ρⱼ < 3e−6`. É um limite de condicionamento.
    Mesmo um mínimo único pode cair abaixo dele. Se não restar nenhuma coluna, ajustar só o intercepto.
- **L6.** Para treinos aceitos com todos os pivôs relativos pelo menos `1e−4`, inclusive o caso de apenas
  intercepto, verificar a exatidão em **cada linha de treino**. Se `3e−6 ≤ mín(ρⱼ) < 1e−4`, L5 permite
  tentar o ajuste sem essa garantia. L7 e L8 continuam valendo.
  1. Calcular o mínimo de referência `(b*, w*)` de L1 ou L2 em precisão superior sobre as entradas `F32`.
     Chamar de `pᵢ*` a previsão real desse mínimo, com a função de ligação aplicada.
  2. Construir um modelo de referência representável com centros `cⱼ = Q(média(xⱼ))`, pesos `uⱼ = Q(wⱼ*)`
     e base `a = Q(b* + Σ wⱼ* cⱼ)`. Calcular em precisão superior
     `qᵢ = Q(ligação(a + Σ uⱼ (xᵢⱼ − cⱼ)))`. Se algum argumento de `Q` exceder a faixa finita, exigir
     recusa por limite numérico. A referência independe dos parâmetros que a implementação devolveu.
  3. Para a previsão devolvida `pᵢ`, exigir `|pᵢ − pᵢ*| ≤ |qᵢ − pᵢ*| + ε`.
     Usar `ε = 1e−5 × σ(y)` na linear e `ε = 1e−5` na logística. Registrar separadamente o erro total
     e a parcela de representação `|qᵢ − pᵢ*|`. A previsão também deve respeitar L8.
- **L7.** A linear resolve diretamente o problema quadrático de L1, antes de arredondar os parâmetros.
  Na logística, começar com intercepto e pesos zero. Seja `F` a soma penalizada atual de L2
  e `Δ = −gᵀd/2` a queda prevista pelo passo completo de Newton `d`, com gradiente `g` dessa mesma
  função. Aceitar convergência se `F = 0` ou `0 ≤ Δ ≤ 1e−12 × F`. Comparar em escala comum para preservar
  razões pequenas. Um teste de parada satisfeito não dispensa L6.
  - Se ainda não convergiu, tentar o passo completo e até 24 reduções à metade, aceitando a primeira queda
    estrita de `F`. Se nenhuma ocorrer, recusar por estagnação. Reavaliar a parada após cada passo aceito,
    inclusive o centésimo. Se ainda não convergiu após 100 passos, recusar por limite de iterações.
  - Nos dois modelos, recusar falha numérica identificada, como parâmetro final fora da faixa finita.
    Na logística, recusar direção sem descida fora da convergência. Não devolver modelo parcial ou não finito.
    Separação perfeita não é motivo de recusa
    por si só e não prevalece sobre L4–L7. Os casos de sucesso obrigatórios estão nos testes abaixo.
- **L8.** `predict` valida a matriz e o modelo, inclusive quando montado à mão. Exige base, centros e pesos
  finitos e exatamente um termo por coluna, com os mesmos nomes na mesma ordem. Calcular a ligação de forma
  estável. Uma exponencial intermediária grande não invalida uma probabilidade finita. Recusar saída fora
  da faixa finita. Para a previsão real `r` **do modelo armazenado**, exigir erro absoluto de até
  `1e−6 × |r| + 2⁻¹⁴⁹` na linear e `1e−6` na logística, sempre com probabilidade em [0, 1].
- **L9.** `Linear` é reutilizável. `Identity` indica a regressão linear e `Logit`, a logística. O escore armazenado
  é `base + Σ weightⱼ (xⱼ − centerⱼ)`. O intercepto nas unidades originais é `base − Σ weightⱼ centerⱼ`.
  No ajuste, guardar os centros de L6 e restaurar a ordem original dos termos, inclusive os de peso zero.

## Ambientes

- **E1.** `reset(semente)` dá o estado inicial. `step(estado, ação)` dá o estado seguinte, a recompensa e a
  situação. `view(estado)` devolve o estado e a observação. O agente só recebe a observação.
- **E2.** Todo sorteio do ambiente vem do estado e o primeiro vem da semente. A mesma semente com as mesmas
  ações dá o mesmo episódio.
- **E3.** `Over` indica término pelas regras do ambiente. `Cut` indica interrupção por limite de passos com
  continuação possível. Se os dois eventos coincidirem, prevalece `Over`. Ao comparar com o Gymnasium,
  mapear `terminated` para `Over`, inclusive com `truncated` verdadeiro. Só `truncated` dá `Cut` e ambos falsos
  dão `Going`.
- **E4.** `play` avalia um agente sem treiná-lo. Devolve a soma das recompensas de cada episódio em ordem,
  incluindo a do último passo uma única vez. Encerra o episódio em `Over`, em `Cut` ou após `limit` passos.
  O limite externo de `play` só interrompe episódios ainda em curso. Recusar zero episódios ou limite zero,
  recompensa não finita ou soma final fora da faixa finita, indicando episódio e passo quando aplicável.
- **E5.** Cada episódio usa a próxima saída do gerador V3, iniciado uma vez com a semente dada e os 12 descartes.
  `act` recebe a observação, sem recompensa, situação ou sinal de início. O estado do agente passa ao episódio
  seguinte. Memória específica por episódio fica para o contrato do primeiro algoritmo de treino.

## Método previsto para os modelos lineares

A proposta é resolver a linear e os passos de Newton da logística por QR em blocos de 64 linhas juntados
dois a dois. Num protótipo em C
com dez colunas e alvo sem ruído, o erro ficou perto de `1e−7`. A conta com `XᵀX` falhou quando uma coluna diferia
de uma combinação de duas outras por um milésimo do desvio padrão. A QR linha a linha perdeu exatidão com um
milhão de linhas. Esses ensaios não verificam L6 nem a convergência de L7 em Bend.

## Como será verificado

Hoje `make check` confere tipos e assinaturas. Os testes abaixo são requisitos para as implementações futuras.
Rodar as comparações em Python no contêiner. Quantizar as entradas em `F32` uma vez e promover os mesmos valores
para a referência. Começar em precisão dupla e aumentar a precisão quando cancelamento, extremos, empate de
arredondamento ou proximidade de um limiar puderem mudar o veredito. Usar inteiros ou razões exatas quando
possível. Se a referência não decidir o caso, registrar a pendência sem aprovar o teste.

A referência matemática decide a correção. Registrar à parte a compatibilidade com o scikit-learn, incluindo
versão, tipos, parâmetros e diferenças. Em M4 aplicar os limites de `F32` explicitamente na referência e passar
`labels=[0,1]` ao comparar uma única classe. Em M2 a verdade constante é erro. A linear sem penalidade recusa
dependência em vez de escolher uma solução de norma mínima. A logística exige penalidade positiva.

### Casos de aceitação e regressão

- **Dados e fronteiras.** Usar capacidades maiores que o comprimento lógico, sobra com NaN e tamanhos que não
  sejam potências de dois. Recusar registros diretos com comprimento zero, árvore irregular, matriz 7 × 9 em uma
  célula, dimensões 65536 × 65536 e nomes repetidos. Conferir ida e volta com o tamandua, inclusive substituição
  e acréscimo. Em toda recusa, conferir a causa, a localização aplicável e o código 22.
- **Métricas.** Incluir casos sorteados, empates e os seguintes resultados sobre entradas quantizadas.
  - Para `y = [16777216,16777218]` e previsões iguais a 16777216, R² vale −1. Para `y = [−a,a]` e previsões
    zero, RMSE vale `a` e R² vale zero, com `a = Q(1e20)` e `a = Q(1e−30)`.
  - Em M3 testar igualdade no corte, escore fora de [0, 1] e recusa de verdade 2 em `accuracy_at`. Em M4
    conferir `y = [0,1]` e `p = [9 × 2⁻²⁵,1]` contra a fórmula estável, além de classe única e recorte nas pontas.
  - Em M5 testar mais de `2^32` pares e o caso de 4097 linhas de cada classe, uma vitória e nenhum empate.
    Exigir `Q(1 / 16785409)`. Para produzi-lo, usar positivos com 4096 zeros e um 0,5 e negativos com um 0,25
    e 4096 uns.
- **Validação.** Comparar V3 com uma segunda implementação e conferir V1–V2. Testar alvo constante com AUC,
  fracionários repetidos, troca do alvo que invalida o equilíbrio, parte fora da faixa, vetor previsto curto,
  alteração dos dados devolvidos e nota não finita. Conferir interrupção na etapa correta e ordem de saída.
- **Modelos.** Verificar L5–L8 contra referência independente, com ruído, médias grandes, escalas distintas,
  colunas quase repetidas e penalidades de `1e−6` a `1e4`. Comparar também `diabetes` e `breast_cancer` com
  `Ridge` e `LogisticRegression` convergidos. Nos casos abaixo, uma recusa indevida também falha no teste.
  - Em L5, permutar as colunas e exigir a mesma decisão e o mesmo nome na recusa. Testar constantes com e
    sem penalidade e os dois lados dos limiares. Na logística com `λ = Q(1e−6)` e `y = [0,1]`, uma coluna
    `[−1,1]` deve dar modelo. Duas cópias de `[−10000,10000]` levam à recusa pelo segundo pivô, próximo de `2e−7`.
  - Na linear sem penalidade, usar `x = [−1,−1,1,1]` e `y = [16777216,16777218,16777216,16777218]`.
    Exigir sucesso. A previsão ideal é 16777217 e a margem de representação é 1.
  - Com o mesmo `x`, tomar `v = [−1,1,−1,1]`, colunas `x` e `x + 2⁻¹³ v` e alvo `v + 2⁻¹² x`.
    Exigir sucesso sem penalidade. Os pesos ideais são `−8192 + 2⁻¹²` e `8192`. A margem de representação
    vale `2⁻¹²` por linha, mesmo com alvo perto de ±1.
  - Verificar os limites de passos e reduções, ordem de colunas em `predict`, termos inválidos e escores
    logísticos extremos. Incluir classes quase separáveis e perfeitamente separáveis admitidas por L5.
- **Ambientes.** Comparar um CartPole dos testes com o Gymnasium a partir do mesmo estado e ação a cada passo.
  Exigir erro absoluto de até `1e−5` por componente, recompensa igual e situação conforme E3. Excluir da
  comparação numérica estados a menos de `1e−4` de um limite das regras. Testar separadamente as quatro
  combinações de sinais de término, o limite externo, a última recompensa e a sequência de sementes de E5.
