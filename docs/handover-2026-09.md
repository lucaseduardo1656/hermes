# Handover — sessão de 2 a 3 de setembro de 2026

Documento de passagem: o que mudou, por quê, o que quebrou no caminho e o
que evitar daqui pra frente. Escrito para quem pega o projeto depois — ou
para mim mesmo, numa sessão futura sem este contexto.

---

## 1. A descoberta que explica todo o resto

O submodule `buildroot/` fixava `ae1bb128`, **um commit que não existe no
upstream**. Era um fork local que carregava `qt6location` e
`maplibre-native-qt` dentro dele. Esse fork se perdeu.

Consequência: qualquer clone novo pegava um Buildroot sem esses pacotes, e
o build morria no `elise` com *"Failed to find required Qt component
Location"*. A última imagem produzida (Qt 6.8.1) é anterior à perda —
**nada tinha sido construído do zero desde então**, e por isso toda a
dívida abaixo estava invisível.

### Regra que nasceu disso

> Pacote que o Buildroot upstream não tem vive em `package/`, na árvore
> externa. **Nunca** dentro do submodule. Um fork do Buildroot é um ponto
> único de falha que já custou o projeto inteiro uma vez.

O pin agora aponta para um commit real do upstream (`c05de97a2b`).

---

## 2. Arquitetura — o que mudou

### Pacotes novos na árvore externa

| Pacote | Por que existe |
|---|---|
| `package/qt6location/` | não existe no Buildroot upstream |
| `package/maplibre-native-qt/` | idem; é quem renderiza o mapa |

Ambos herdam `$(QT6_VERSION)` e `$(QT6_SITE)`, então acompanham upgrades
do Qt sozinhos.

**Ambos precisam de patch pelo mesmo motivo:** projetos Qt assumem um Qt
completo. O `qt6location` faz `assertTargets(... Test QuickTest ...)` e dá
`return()` **silencioso** no repo inteiro se faltar um — resultado é
`ninja: no work to do`, instalação vazia, e a falha aparecendo só depois no
consumidor. O `maplibre-native-qt` tem a mesma forma via
`add_subdirectory(test)` incondicional. O Buildroot não constrói os módulos
de teste do Qt, e uma headunit não tem por que embarcá-los.

`maplibre-native-qt` fixa um commit do `main`, não a release v3.0.0: aquela
é de 2024 e anterior ao Qt 6.11; o `main` traz *"Update to Qt 6.11.2"*.

### Opção de download que economiza horas

O `support/download/git` do Buildroot clona histórico completo de todos os
submodules e **descarta tudo** ao empacotar (`mk_tar_gz ... ".git/*"`).
Para o maplibre isso eram 5+ GB para produzir um tarball de 421 MB. Um
clone raso (`--depth 1 --recurse-submodules --shallow-submodules`)
empacotado à mão em `dl/` produz o mesmo tarball.

**Armadilha:** o nome precisa do sufixo de formato — `<pkg>-<sha>-git4.tar.gz`.
Sem ele o Buildroot ignora o arquivo e clona do zero.

**Segunda armadilha:** `--shallow-submodules` falhou em 4 vendors do
maplibre (`supercluster`, `vector-tile`, `metal-cpp`, `webgpu-cpp`),
deixando diretórios vazios. O script `rebuild-maplibre.sh` audita conteúdo
antes de empacotar por causa disso.

### GPS — BN-880 na UART0

- `dtoverlay=uart0-pi5` cria `/dev/ttyAMA0` no GPIO14/15. O console deste
  board já está em `ttyAMA10` (header de debug), então não colide.
- **`serial-getty@ttyAMA0` precisa ser mascarado** — o systemd sobe um getty
  em qualquer tty que encontre, e ele disputa a porta com o gpsd comendo o
  NMEA. Sintoma: gpsd ativo, device correto, nenhum dado.
- `hermes-gnss-assist` injeta hora e posição por `UBX-MGA-INI` antes de
  qualquer coisa abrir a porta.

**Por que a assistência importa:** sem efeméride o receptor decodifica a
mensagem de navegação do ar a 50 bit/s, precisando de ~30 s de lock
ininterrupto **por satélite**. Sob céu fraco esse download nunca completa e
ele fica em "satélites visíveis, sem fix" indefinidamente — **não converge
gradualmente**. Parece defeito de hardware e não é.

### Bússola — QMC5883L

Lê o I2C direto em `/dev/i2c-1`, endereço `0x0d`. Declinação magnética em
`/etc/hermes/compass.conf` (é propriedade de onde o carro está, não do
programa).

### Linguagem visual

`System.designKey` alterna entre `"m3"` e `"nothing"` em tempo de execução.
Os pontos de alavanca são poucos porque a camada já era centralizada:

- `Tokens.rounding.scale` é multiplicador que os componentes já respeitam
- toda a paleta M3 passa por `_container()` e `_onContainer()` no
  `Colours.qml` — neutralizar o tint ali deixa tudo monocromático sem
  tocar em nenhum call site

---

## 3. Erros cometidos, e o que os teria pego

Registro honesto. O padrão é único e vale mais que a lista: **verifiquei
que as coisas compilavam e subiam, não que faziam o que deviam.**

### Deploy que matou o aparelho

Deixei um vigia de auto-deploy armado **depois** de descobrir que o Pi
rodava Qt 6.8.1 e o build produzia 6.11.1. Ele disparou sozinho, o
`deploy.sh` sobrescreveu o binário com `mv` (sem backup), e a tela morreu.

> Antes de qualquer deploy: conferir versão de Qt **e de glibc** dos dois
> lados. Conferi os símbolos do binário e esqueci os das bibliotecas que
> estava copiando — `libQt6Qml` exigia `GLIBC_2.44` contra 2.42 do Pi.

### QML que não sobe, e o build não acusa

Atribuir `font:` **e** `font.pixelSize:` no mesmo objeto é **erro** de QML,
não aviso. Derruba o arquivo com *"Property has already been assigned a
value"*, cascateia para tudo que o importa, e **nem o build host nem o
`qmlcachegen` pegam** — só falha ao carregar.

> `qmllint -I <qml-path> -I ui ui/*.qml` pega
> (`duplicate-property-binding`). Está no ciclo agora. Validado injetando o
> bug de propósito.

### Calibração que aceitava qualquer coisa

Escrevi o rastreamento de cobertura em 12 setores **e** um
`finishCalibration()` que só exigia amplitude `> 1.0` — ruído passa. Medição
construída e nunca consultada. Compilava, subia, não dava erro, e estava
quebrada.

> Testar o **caminho de uso**, não só o de inicialização. Nenhuma das
> minhas checagens exercitava a calibração.

### Corrigir um bug e desmascarar outro

Consertei o debounce faminto dos POIs sem otimizar a função que ele
mantinha represada — o revisor tinha avisado explicitamente. O Pi foi a uma
carga onde o próprio ssh dava timeout.

> Quando uma correção libera código que estava represado, o que ele faz
> passa a importar.

### Erros de ferramenta (a maioria)

- `pgrep`/`grep` casando com a **própria linha de comando** — me fez
  reportar "ainda clonando" e "elise rodando" quando não estavam. Usar
  `/proc/$pid/exe` e comparar PID.
- `git commit` grava **o índice inteiro**, não os paths do `git add`
  anterior. Deleções de `git rm` vazaram para o commit errado, duas vezes.
- Replace em massa com padrões aninhados: trocar `parent._isDot` antes de
  `parent.parent._isDot` produz `parent._poiMarker._isDot`.
- Patch escrito à mão erra o contexto. Gerar com `diff -u` e validar com
  `patch --dry-run` **antes** de gastar ciclo de build.

---

## 4. Dicas para seguir

### Como saber se o build travou

- **CPU alta com `cc1plus`/`ninja`** → compilando, tudo certo
- **CPU perto de zero, log só com porcentagem** → download preso; matar e
  baixar em paralelo (o CDN do Rust deu 75 KB/s contra 868 KB/s numa
  conexão nova)
- **CPU zero, log parado** → travou de verdade

### Falha de link com símbolo indefinido

Quase sempre é pacote construído **antes** de uma opção ser selecionada. O
Buildroot decide reconstruir olhando se o pacote já foi construído, não se
as opções mudaram. Remédio: `make <pkg>-dirclean`.

Foi o que aconteceu com o `sqlite`: habilitar `QT6BASE_SQLITE` selecionou
`SQLITE_ENABLE_COLUMN_METADATA`, mas o sqlite já estava construído sem a
flag.

### Deploy por SSH x imagem

`scripts/deploy.sh` grava em `/usr/bin/elise` no rootfs — **sobrevive a
reboot, não a reflash**. O pacote `elise` usa `SITE_METHOD = local`, então o
Buildroot **não detecta** mudanças nos fontes sozinho.

> Depois de validar por SSH: `make -C buildroot elise-rebuild` seguido de
> `make -C buildroot`. Sem o `-rebuild` a imagem fica para trás em silêncio.

### O Pi mantém o GPIO 5V em standby

Com o Pi desligado (LED vermelho), o barramento de 5V dos pinos **continua
energizado**. Consequências:

1. Um chip I2C travado **não é resetado** por reboot, shutdown nem reflash.
   Só desconectando o VCC do módulo. Sintoma: `controller timed out` no
   dmesg (≠ NACK — NACK é rápido e significa "ninguém nesse endereço";
   timeout significa que o barramento não funciona).
2. **Na instalação do carro isso vira dreno de bateria.** Prever corte
   junto com a ignição.

### Alimentação do Pi 5

Quer 5,1 V / 5 A (27 W) por USB-C PD. Powerbank comum entrega 5V/2,4A ou
faz PD só em 9/12 V — nenhum serve. No carro: conversor DC-DC 12→5 V de 5 A
**com capacitor de bulk generoso**, senão a queda de tensão na partida
reinicia o Pi e corrompe o cartão.

### Para-brisa atérmico

Comum no Brasil, bloqueia GPS com força. Muitos carros têm uma janelinha
sem película perto do retrovisor, feita para isso. Verificar antes de fixar
a antena.

---

## 5. Pendências conhecidas

### Revisão de código não aplicada por completo

Três revisores especialistas mapearam ~30 achados. Os críticos foram
corrigidos; ficaram:

- **Duas bibliotecas de design vivas** — `Theme`+`System` (px) e
  `Tokens`+`Colours` (pt), misturadas em 17 arquivos. ~35 sobrescritas de
  fonte ainda presas à escala legada. Unificar muda valores visuais; fazer
  com alguém olhando a tela.
- **Nomenclatura divergente** — `text`/`label`/`title` e
  `subtext`/`status`/`subtitle` para os mesmos papéis.
- **`ListRow` declarado canônico e ignorado** — as três listas de
  Wi-Fi/Bluetooth reimplementam o delegate à mão e divergem entre si.
- **`ingestOverpass` bloqueia a UI** — parse de JSON de vários MB com
  `QSqlQuery` preparado **dentro** do loop, dezenas de milhares de vezes,
  síncrono na thread da GUI.

### Não testado dirigindo

Tudo que envolve movimento foi validado só por "compila, sobe, sem erro":
manobra em rotatória, recálculo de rota se recuperando, POIs atualizando em
movimento, detecção de chegada, bússola mantendo proa parado.

### Recuperação automática de barramento I2C

O kernel sabe fazer: se o device tree declarar `scl-gpios` e `sda-gpios`, o
driver emite 9 pulsos de clock para forçar o escravo a soltar a linha.
Resolveria o travamento **sem intervenção física**. Não configurado.


---

## 6. Bússola — a saga completa, porque ela ensina mais que o resultado

Levou seis rodadas de correção. Vale registrar cada uma, porque as cinco
primeiras trataram sintoma e só a última achou a causa.

1. **"Calibra sem eu girar"** → `finishCalibration()` só exigia amplitude
   `> 1.0`. Contagens cruas estão na casa dos milhares; ruído passava.
2. **"Calibra sem eu girar" (de novo)** → aumentei o limiar de setores. Não
   adiantou, porque o problema não era o limiar.
3. **A causa real** → o binning usava o ângulo do **desvio em relação ao
   centro corrente**. Com o sensor parado, o centro se assenta na média do
   ruído e cada amostra aponta numa direção **aleatória** — o ruído varria
   os 12 setores em segundos. Corrigido exigindo raio ≥ 120 contagens.
4. **"A agulha não anda"** → ela seguia `heading`, que antes da calibração é
   o ângulo do **vetor completo** do campo, dominado pelo ferro duro. Quase
   não varia. Os setores usam o desvio, que varia. Grandezas diferentes.
5. **"Aponta errado"** → duas convenções de bússola existem e eu misturei:
   *North Up* (mostrador fixo, agulha gira) e *Bow Up* (mostrador gira,
   marca fixa). Fixei os rótulos **e** girei a agulha pela proa.
6. **"Gira ao contrário"** → os eixos deste QMC5883L correm ao inverso da
   convenção. `atan2(y, x)` → `atan2(-y, x)`, nos **dois** lugares (heading
   e binning), senão setor e agulha discordam.

### O que fica disso

- **Declinação e desvio de montagem são grandezas distintas.** A primeira
  depende de onde o carro está; a segunda, de como o módulo foi fixado.
  Somadas num número só, reposicionar o módulo corrompe silenciosamente a
  correção geográfica. Estão separadas agora (`compass/declination` e
  `compass/mountOffset`).
- **Aceitar meia calibração é pior que recusar.** O centro da elipse é
  puxado para o arco coberto e o resultado é uma proa *confiantemente*
  errada.
- **O barramento I2C trava e o Pi não reseta.** Ver seção 4.

---

## 7. Linguagem visual selecionável

`System.designKey` alterna `"m3"` / `"nothing"` em runtime. Implementado
como variante, não substituição, para poder comparar no aparelho.

Os pontos de alavanca são poucos porque a camada já era centralizada:

- `Tokens.rounding.scale` é multiplicador que os componentes já respeitam —
  `ButtonBase` usa no raio da pílula e `StyledSwitch` troca para `SquareCap`
  quando chega a zero
- toda a paleta M3 passa por `_container()` e `_onContainer()`; neutralizar
  o tint ali deixa tudo monocromático **sem tocar em nenhum call site**
- JetBrains Mono já era a fonte; faltava só caixa alta e tracking nos
  rótulos

**Não alcança** os ~35 lugares que escrevem `font.pixelSize: Theme.font*`
direto. Esses continuam presos à escala legada em px.

---

## 8. Performance do mapa

Corrigir o debounce faminto **desmascarou** um problema que ele represava —
o Pi foi a uma carga onde o próprio ssh dava timeout. Três custos que se
multiplicavam, todos na thread de UI:

- `LIMIT 8000` sem `ORDER BY` cortava por rowid, e um `QVariantMap` de nove
  chaves era montado para **toda** linha aprovada, milhares por chamada,
  quase todas descartadas em seguida
- declutter O(N²): varredura linear sobre até 280 pontos aceitos, por
  candidato — milhões de `cos`/`sqrt`
- no QML, cada um dos 280 marcadores declarava **seu próprio par** de
  `Component` mais um `Loader`: 840 objetos criados e destruídos por
  atualização, para uma diferença que é só tamanho, borda e ícone

Depois: banco faz o ranking, declutter em grade espacial (só a vizinhança
3×3), `QVariantMap` só para sobreviventes, e um item por marcador.
Load 2,45 → 1,41.

---

## 9. Próximo passo planejado: assistente com tool calling

Inspiração declarada: o Grok nos Tesla. Levantamento do que existe hoje:

```
hermes-ipc: 1 interface  →  org.hermes.System1 (Reboot, PowerOff, SetHostname)
controllers: Q_INVOKABLE existe, mas só alcançável de dentro do processo
```

**As capacidades do carro não têm superfície externa.**

Arquitetura proposta — estender o `hermes-ipc` com `org.hermes.Assistant1`,
não criar caminho novo:

- **Isolamento de processo**: a ponte com o modelo é código de rede,
  falível, e o modelo é remoto. Se travar, não pode levar o mapa junto com
  o carro andando. Um servidor HTTP dentro do `elise` não daria essa
  fronteira.
- **Schema por introspecção**: o XML do D-Bus já gera os proxies C++; pode
  gerar também as definições de ferramenta. Uma fonte de verdade só —
  senão contrato e schema divergem e o modelo chama método que não existe.
- **Testabilidade**: dá para exercitar por linha de comando, sem modelo no
  meio.

**A parte que o Tesla acerta:** não é chat com botões, é tool calling com
**trava de contexto**. Ações precisam de metadados por ação — velocidade
máxima permitida, se exige confirmação, se é reversível — não só assinatura
e parâmetros. Tocar música a 100 km/h é seguro; mexer em rede não é; "me
leve para casa" com rota ativa deveria confirmar, não substituir em
silêncio.

Definir isso no contrato desde o início é muito mais barato que enxertar
depois.

**Pergunta em aberto que muda o desenho:** o modelo roda só remoto, ou o Pi
mantém algo local para quando não houver sinal? Isso decide se a ponte
precisa de fila e degradação offline desde já.
