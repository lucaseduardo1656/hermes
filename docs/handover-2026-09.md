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
