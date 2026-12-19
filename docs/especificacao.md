# Especificação da sucuri

Aprendizado de máquina em Bend puro. O contrato tem duas partes: os tipos e as assinaturas, em
[`sucuri.bend`](../sucuri.bend), que o Bend confere; e o comportamento, aqui. Mudou um dos dois, muda o contrato antes
do código. **Nada está implementado ainda.**

## Escopo

Da tabela à previsão: amostra, métricas, validação cruzada, regressão linear e regressão logística de duas classes. E a
forma de um ambiente de aprendizado por reforço. Árvores, redes neurais e agentes ganham contrato próprio quando
começarem, sobre as formas comuns daqui. Também ficam para depois: mais de duas classes, pesos por linha e partes por
grupo ou por tempo.

Todo número é `F32`, o único tipo real do Bend 2.0.40. Toda função que pode falhar devolve um `Res`, com uma mensagem
que diz o que estava errado e onde, e o número com que o programa termina se ninguém tratar o erro: sempre 22, como no
tamandua. Nenhuma corrige a entrada em silêncio. Linhas e colunas são contadas a partir de 1 nas mensagens.

## Formas comuns

Um vetor em Bend tem um dono só. Por isso uma função que recebe dados os devolve junto com a resposta, `With(X, A)`, e
`use` abre o par. `cross` e `play` só dependem destas formas:

| | Forma |
|---|---|
| treinar | `C -> Sample -> Res(With(Sample, M))` |
| prever | `M -> Mat -> Res(With(Mat, Vec))` |
| dar nota | `Guess -> Res(With(Guess, F32))` |
| ambiente | `U32 -> S`, `S -> A -> Step<S>` e `S -> With(S, O)` |
| agir | `M -> O -> With(M, A)` |

A configuração `C` é um valor comum e pode vir da linha de comando. O modelo `M` pode ser de qualquer tipo, inclusive um
que não se copia, como uma rede com os pesos em vetores: `cross` usa cada modelo uma vez, e `act` devolve o seu. As
funções entram como argumentos `~`, fixados na compilação, na ordem de [`sucuri.bend`](../sucuri.bend).

## Dados

- **D1.** `Mat` é uma matriz por linhas com o nome de cada coluna; `Vec`, um vetor; `Sample`, uma matriz e um vetor com
  o mesmo número de linhas. Só existem com pelo menos uma linha e uma coluna, **todos os valores finitos**, e um vetor
  com lugar para todos eles. Duas colunas não têm o mesmo nome. `mat`, `vec` e `sample` conferem isso e são o único
  jeito de construí-los; quem os recebe não confere de novo. O que o vetor tem depois da última linha não importa e pode
  ser qualquer coisa, até NaN.
- **D2.** Um valor faltante ou infinito é recusado com a coluna e a linha: `column "Age", row 6: missing or not finite`.
- **D3.** `sample_of(colunas, alvo, tabela)` e `features_of(colunas, tabela)` leem de uma tabela do tamandua. O alvo não
  pode estar entre as colunas, e nenhuma coluna pode ser pedida duas vezes. `put` grava um vetor como coluna de uma
  tabela com o mesmo número de linhas. Um inteiro acima de 2^24 chega arredondado, como o tamandua documenta.

## Métricas

Recebem um `Guess`: a verdade e a previsão, com o mesmo número de linhas. Um resultado que não é finito é recusado.

- **M1.** `rmse`, `mae`: raiz do erro quadrático médio e erro absoluto médio.
- **M2.** `r2`: `1 - Σ(y - p)² / Σ(y - média de y)²`. Verdade constante é recusada.
- **M3.** `accuracy`: parte das linhas em que as duas classes são iguais. Classe é um número inteiro; outra coisa é
  recusada, porque costuma ser uma probabilidade. `decide(corte, p)` dá 1 onde `p >= corte` e 0 no resto, e
  `accuracy_at(corte, ...)` faz as duas coisas. O corte é finito.
- **M4.** `log_loss`: média de `-ln(p)` onde a verdade é 1 e de `-ln(1 - p)` onde é 0. Verdade fora de {0, 1} ou
  previsão fora de [0, 1] é recusada. A previsão é limitada a [2^-23, 1 - 2^-23], como o scikit-learn faz com `F32`.
- **M5.** `auc`: a probabilidade de uma linha de verdade 1 ter previsão maior que uma de verdade 0, com empate valendo
  meio. As contagens são inteiros exatos de 64 bits, em dois `U32`, para qualquer número de linhas; só a conversão para
  `F32` e a divisão arredondam. Verdade fora de {0, 1} ou com uma classe só é recusada.
- **M6.** Nas demais, as somas são compensadas: o erro não cresce com o número de linhas.

## Validação

- **V1.** `folds(k, semente, amostra)` sorteia as linhas em k partes cujos tamanhos diferem em no máximo 1.
  `2 <= k <= linhas`; fora disso é recusado.
- **V2.** `stratified` faz o mesmo e, além disso, a contagem de cada valor do alvo difere em no máximo 1 entre as
  partes. Um valor com menos de k linhas é recusado, o que também barra um alvo contínuo. Assim todo treino vê todas as
  classes.
- **V3.** A mesma semente dá as mesmas partes em qualquer máquina. O sorteio é este: o gerador sfc32 começa em
  `(a, b, c, contador) = (0, semente, 0, 1)` e descarta 12 números; cada linha, em ordem, recebe o número seguinte; as
  linhas são ordenadas por ele, e empate fica na ordem original. Em `stratified`, uma segunda ordenação estável, pelo
  valor do alvo, vem depois. A linha na posição i, de 0, vai para a parte `i mod k`.
- **V4.** Só `folds` e `stratified` constroem um `Folds`. `cross` recusa um que tenha outro número de linhas que a
  amostra. Ela treina k vezes, cada uma sem uma das partes, e prevê a parte que ficou fora. Devolve a nota de cada
  parte e, para cada linha, a previsão do modelo que não a viu. Quem chama escolhe a função de nota.
- **V5.** `cross` para no primeiro erro de treino, previsão ou nota, e a mensagem diz em que parte foi. Não há
  resultado parcial: por exemplo, `auc` numa parte com uma classe só é erro, e `stratified` é o que o evita.
- **V6.** `cross` avalia o modelo, e não o preparo da tabela. Uma média usada para preencher faltantes antes dela já viu
  todas as linhas, e a nota sai um pouco otimista. Enquanto não houver preparo por parte, isso é um limite conhecido.

## Modelos lineares

A previsão é `b + Σ w·x`, e a da logística é `1 / (1 + e^-(b + Σ w·x))`.

- **L1.** `linear(penalidade, amostra)` minimiza `Σ (y - b - x·w)² + penalidade·Σ w²`.
- **L2.** `logistic(penalidade, amostra)` minimiza `Σ perda + penalidade/2·Σ w²`, com a perda de M4 sem limite. É o
  `LogisticRegression` do scikit-learn com `C = 1/penalidade`. O alvo só tem 0 e 1, e os dois aparecem.
- **L3.** O termo `b` não é penalizado. Os pesos são os das colunas como vieram. A padronização feita por dentro não
  muda o mínimo, porque a coluna j, dividida pelo seu desvio `s_j`, leva a penalidade `penalidade / s_j²`. Coluna
  constante tem peso 0. Com y constante, a linear dá pesos 0 e prevê essa constante.
- **L4.** A penalidade é finita e não negativa. Na logística é maior que zero: sem ela, classes que as colunas separam
  sem erro não têm resposta finita.
- **L5.** Uma coluna é dependente quando o seu pivô na QR é menor que `3e-6` da norma da coluna, as duas coisas já com a
  penalidade e medidas no primeiro passo, em que todas as linhas têm o mesmo peso. Sem penalidade, e com as colunas
  padronizadas, esse quociente é a raiz da parte da variância que as outras não explicam. Uma coluna dependente é
  recusada pelo nome, porque a resposta não é única em `F32`. A penalidade aumenta o pivô: uma coluna constante passa
  com qualquer uma positiva, e uma coluna repetida, de desvio s em n linhas, com uma acima de cerca de `5e-12·n·s²` na
  linear e de `1e-12·n·s²` na logística.
- **L6.** Exatidão nas linhas do treino, contra o mínimo calculado em precisão dupla com as mesmas entradas `F32`: a
  previsão da linear difere em até `1e-5` desvios padrão de y, e a probabilidade da logística em até `1e-5`. Vale com
  pivôs relativos a partir de `1e-4`. Entre `3e-6` e `1e-4` o modelo sai, mas sem essa garantia.
- **L7.** O treino termina quando a queda prevista para o passo seguinte é desprezível perto da soma minimizada, ou
  quando ela para de cair por causa do arredondamento. Um passo que aumenta a soma é cortado ao meio até deixar de
  aumentar. Com 100 passos sem terminar, ou um número acima do maior `F32`, é recusado. Nunca sai um modelo com valor
  não finito. Classes que as colunas separam sem erro têm resposta com penalidade a partir de `1e-6`.
- **L8.** O modelo guarda os nomes das colunas. `predict` recusa uma matriz com outras colunas ou em outra ordem.
  Também recusa uma previsão que passa do maior `F32`.
- **L9.** Um modelo linear é um valor comum: pode ser usado quantas vezes for preciso. Ele guarda cada coluna
  a partir do seu centro, e o `b` de L1 e L2 é `base - Σ weight·center`.

## Ambientes

- **E1.** Um ambiente são três funções: `reset(semente)` dá o estado inicial; `step(estado, ação)`, o estado seguinte, a
  recompensa e a situação; `view(estado)`, a observação. O agente só recebe a observação.
- **E2.** Todo sorteio do ambiente vem do estado, e o primeiro, da semente. A mesma semente com as mesmas ações dá o
  mesmo episódio.
- **E3.** A situação distingue `Over`, um fim pelas regras, de `Cut`, um corte por limite de passos. Depois de `Over`
  não há mais recompensa; depois de `Cut` haveria. A distinção é para quem treina, e `play` trata as duas do mesmo
  jeito.
- **E4.** `play` **avalia** um agente; não treina. Joga `episodes` episódios e devolve a soma das recompensas de cada
  um, na ordem, com a do último passo incluída. Um episódio acaba em `Over`, em `Cut` ou depois de `limit` passos. Zero
  episódios ou limite zero é recusado, e também uma soma não finita.
- **E5.** A semente de cada episódio é o número seguinte do gerador de V3, começado com a semente dada e já sem os 12
  descartados. `act` recebe só a observação: não vê recompensa, situação nem começo de episódio. O que o agente guarda,
  como o estado de um sorteio, passa de um episódio ao outro. A forma de treinar um agente, e a de um agente com memória
  por episódio, vêm com o contrato do primeiro algoritmo.

## Método previsto para os modelos lineares

Não faz parte do contrato, mas é o que torna L6 possível em `F32`. Os dois modelos usam passos de Newton, com a matriz
do passo vinda de uma fatoração QR das linhas, em blocos de 64 juntados dois a dois. Num protótipo em C, com dez colunas
e alvo sem ruído, o erro ficou perto de `1e-7`. Com a `XᵀX`, a conta falhou quando uma coluna diferia de uma combinação
de duas outras por um milésimo do desvio padrão; e uma QR linha a linha perdeu a exatidão com um milhão de linhas. L6
ainda não foi medida com ruído, penalidade nem na logística. Se a medição mostrar outro limite, ele muda aqui.

## Como será verificado

Hoje `make check` confere os tipos e as assinaturas. Cada função só conta como pronta com a sua parte destes testes, que
rodam no contêiner. O Python só aparece aqui.

- **Métricas:** casos sorteados com empates, contra o scikit-learn com as mesmas entradas `F32`. Tolerância relativa de
  `1e-6`; a acurácia e a AUC, até o último arredondamento. Um caso de AUC passa de 2^32 pares.
- **Validação:** as partes, iguais às de uma segunda implementação em Python de V3, e as contagens de V1 e V2.
- **Modelos:** o mínimo em precisão dupla, por uma conta própria no Python, com ruído no alvo, médias grandes, escalas
  diferentes, colunas quase repetidas, penalidades de 1e-6 a 1e4 onde L5 aceita, classes quase separáveis e classes
  separadas sem erro com penalidade de 1e-6, que precisam de resposta; e os conjuntos reais `diabetes` e
  `breast_cancer`, contra `Ridge` e `LogisticRegression` com tolerância apertada.
- **Dados:** os vetores dos testes têm lixo depois da última linha, e o número de linhas raramente é potência de 2.
- **Ambientes:** um CartPole escrito nos testes, contra o do Gymnasium, um passo de cada vez: os dois partem do mesmo
  estado sorteado, cada número do estado seguinte difere em até `1e-5`, e a recompensa e a situação são iguais. Estados
  a menos de `1e-4` de um limite das regras ficam de fora.
- **Mensagens e recusas:** casos escritos, com a saída esperada.

Diferenças deliberadas do scikit-learn: `r2` com verdade constante é erro, e não 0 ou 1; a regressão sem penalidade com
colunas dependentes é erro, e não a solução de norma mínima; a logística sem penalidade não existe.
