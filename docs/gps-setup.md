# GPS Setup — Hermes/Elise

## Arquitetura

```
┌──────────────────┐      UDP 29998       ┌──────────┐      TCP 2947      ┌──────────────┐
│  Celular (app    │ ────────────────────▶ │   gpsd   │ ────────────────▶ │ Elise (Qt6)  │
│  NMEA-UDP)       │   NMEA $GPRMC etc.   │  Pi 5    │   JSON TPV       │ GpsController│
└──────────────────┘                      └──────────┘                    └──────────────┘
```

O celular roda um app que envia frases NMEA via UDP para o Pi. O `gpsd` converte
NMEA em JSON TPV e serve na porta TCP 2947. O Elise conecta via `QTcpSocket` em
`127.0.0.1:2947` e parseia o JSON.

---

## Cadeia de dados

| Camada | Protocolo | Endereço | Formato |
|--------|-----------|----------|---------|
| Celular → gpsd | UDP | `0.0.0.0:29998` | NMEA (`$GPRMC`, `$GNGGA`, etc.) |
| gpsd → Elise | TCP | `127.0.0.1:2947` | JSON (`{"class":"TPV",...}`) |

---

## Configuração no Pi (runtime)

Estas foram as alterações feitas diretamente no Pi durante o debug.
**Não são persistentes entre reimagens** — ver seção "Buildroot overlay" para
a configuração que sobe no boot limpo.

### `/etc/default/gpsd`

```bash
DEVICES="udp://0.0.0.0:29998"
GPSD_OPTIONS="-n -G"
USBAUTO="false"
```

- `DEVICES` — fonte NMEA via UDP (todas as interfaces, porta 29998)
- `-n` — não esperar clientes para pollar o GPS
- `-G` — escutar TCP 2947 em todas as interfaces (necessário para Elise)

### Serviço systemd standalone

Criado `/etc/systemd/system/gpsd-standalone.service` porque o socket activation
padrão do Buildroot conflita com `-G` no Pi 5 (IPv6 indisponível):

```ini
[Unit]
Description=GPS Daemon (standalone UDP source)
After=network.target

[Service]
Type=simple
ExecStart=/usr/sbin/gpsd -n -N -G -S 2947 udp://0.0.0.0:29998
Restart=on-failure
RestartSec=2

[Install]
WantedBy=multi-user.target
```

- `-N` — foreground (necessário para `Type=simple`)
- `-S 2947` — porta TCP explícita
- Socket activation do gpsd.socket foi desabilitado (`systemctl mask gpsd.socket`)

### Dependência do hermes.service

Adicionado override em `/etc/systemd/system/hermes.service.d/gps.conf`:

```ini
[Unit]
After=gpsd-standalone.service
Wants=gpsd-standalone.service
```

Garante que o gpsd sobe antes do Elise.

---

## Configuração do Buildroot overlay (boot limpo)

Estes arquivos no repo definem o comportamento padrão ao gravar a imagem:

### `board/hermes-pi5/rootfs-overlay/etc/default/gpsd`

```bash
DEVICES="udp://0.0.0.0:29998"
GPSD_OPTIONS="-n -G"
USBAUTO="true"
```

### `board/hermes-pi5/rootfs-overlay/etc/systemd/system/gpsd.socket.d/no-ipv6.conf`

Desabilita bind IPv6 (que falha no Pi 5):

```ini
[Socket]
ListenStream=
ListenStream=/run/gpsd.sock
ListenStream=127.0.0.1:2947
```

### `board/hermes-pi5/post-build.sh` (linhas 49-66)

Ativa o `gpsd.socket` via socket activation e escreve o `/etc/default/gpsd` default.

> **Nota:** A configuração atual do overlay usa socket activation. Se for
> migrar para o serviço standalone (recomendado para consistência com o
> debug), atualize o `post-build.sh` e crie o `gpsd-standalone.service`
> no overlay.

---

## GpsController (Elise)

Classe C++ em `src/elise/core/GpsController.cpp`:

- Conecta via `QTcpSocket` em `127.0.0.1:2947`
- Envia `?WATCH={"enable":true,"json":true}\n` ao conectar
- Parseia linhas JSON, filtra apenas `"class":"TPV"`
- Expõe ao QML: `valid`, `coordinate`, `speed`, `direction`, `horizontalAccuracy`
- Reconexão automática: 3 segundos após desconexão (`QTimer::singleShot`)
- Grace timer: mantém `valid=true` por 6s após último fix bom

### Consumidores

| Controller | Uso |
|-----------|-----|
| `RoadInfoController` | Posição para alertas de velocidade e POIs |
| `WeatherController` | Clima baseado na localização (fallback: IP geolocation) |
| QML `GPS` | Context property para mapas e UI |

---

## Troubleshooting

### Confirmar que o celular envia NMEA

```bash
# Compilar udplisten (listener UDP mínimo, cross-compile para aarch64)
CC=buildroot/output/host/bin/aarch64-buildroot-linux-gnu-gcc
$CC -o /tmp/udplisten tools/udplisten.c -static
scp /tmp/udplisten root@<PI_IP>:/tmp/

# Rodar no Pi (escuta 8 pacotes e sai)
ssh root@<PI_IP> '/tmp/udplisten 29998'
```

Saída esperada:
```
listening UDP 29998
from 10.144.227.175: $GPRMC,004124.00,A,2000.811616,S,04533.170399,W,...
from 10.144.227.175: $GNGGA,004124.000,2000.8116,S,04533.1704,W,1,19,...
```

### Verificar gpsd escutando TCP 2947

```bash
grep "0B83" /proc/net/tcp
# Esperado: 00000000:0B83 ... 0A  (0A = LISTEN)
```

### Verificar Elise conectado

```bash
grep "0B83" /proc/net/tcp | grep " 01 "
# Esperado: 01 = ESTABLISHED
```

### Testar gpsd manualmente

```bash
# Matar gpsd atual
killall gpsd

# Rodar com debug máximo
gpsd -n -N -G -D 8 udp://0.0.0.0:29998 2>/tmp/gpsd.log &

# Verificar TPV
gpspipe -w -T 5 | grep TPV

# Verificar log
grep -iE "udp|29998|open|read|TPV" /tmp/gpsd.log | head -20
```

### Diagnosticar por que o Elise não recebe GPS

1. **gpsd rodando?** `ps | grep gpsd`
2. **TCP 2947 aberto?** `grep "0B83" /proc/net/tcp`
3. **Elise conectado?** `grep "0B83" /proc/net/tcp | grep " 01 "`
4. **TPV chegando?** `gpspipe -w -T 3 | grep TPV`
5. **Reiniciar Elise:** `systemctl restart hermes.service`

### Erro comum: `stat(udp://0.0.0.0:29998) failed`

Acontece quando o gpsd é iniciado via systemd e o argumento URL é interpretado
como path de arquivo. Solução: usar `Type=simple` com `-N` (foreground) e
passar o device direto no `ExecStart`:

```ini
ExecStart=/usr/sbin/gpsd -n -N -G -S 2947 udp://0.0.0.0:29998
```

### Erro comum: IPv6 bind falha

```
gpsd:ERROR: Can't bind to IPv6/TCP port 2947(2947), Cannot assign requested address(99)
```

Inofensivo — o Pi 5 pode não ter IPv6 habilitado. O gpsd continua funcionando
em IPv4. Para silenciar, use o override `no-ipv6.conf` no socket unit.
