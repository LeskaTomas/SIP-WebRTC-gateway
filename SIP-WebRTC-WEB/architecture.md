## 3. Architektura testovacího prostředí

Testovací architektura je navržena jako kontejnerizované prostředí v systému **Docker** (zdrojové soubory a konfigurační šablony jsou uloženy v repozitáři [LeskaTomas/SIP-WebRTC-gateway](https://github.com/LeskaTomas/SIP-WebRTC-gateway)). Jádrem systému je pobočková ústředna **Asterisk** využívající signalizační zásobník **PJSIP**, který v celé topologii plní roli komunikační SIP–WebRTC brány.

### 3.1 Infrastruktura a síťová topologie

Celý systém je rozdělen do tří logických uzlů propojených v lokální virtualizované síti:

* **WebRTC klient (linka `6001`):** Jednostránková webová aplikace (`index.html`) využívající knihovnu **JsSIP** (`jssip.min.js`). K ústředně se registruje pod identifikátorem `sip:6001@localhost` přes rozhraní WebSocket (`ws://localhost:8088/ws`) a slouží jako iniciátor i příjemce hovorů v prohlížečích **Google Chrome** a **Mozilla Firefox**.
* **SIP–WebRTC brána (Asterisk PJSIP):** Běží v Docker kontejneru a zajišťuje registraci poboček, překlad signalizace mezi protokolem WebSocket (`8088/tcp`) a klasickým SIP (`5060/udp`), ukončení šifrování DTLS-SRTP pro WebRTC větev a přeposílání mediálních rámců na klasickou SIP větev.
* **Klasický SIP klient (linka `6002` / Zoiper 5):** Softwarový VoIP telefon **Zoiper 5** připojený standardním protokolem SIP/UDP. Přijímá hovory z webového prohlížeče a umožňuje ověřit plnohodnotný obousměrný přenos hlasu bez transkódování.

| Uzel / Role | Linka (Extension) | Klient / Technologie | Transport a rozhraní | Zabezpečení médií |
| :--- | :--- | :--- | :--- | :--- |
| **Webový klient** | `6001` | Prohlížeč + JsSIP (`index.html`) | WebSocket (`ws://localhost:8088/ws`) | Povinné SRTP (DTLS-SRTP) |
| **Ústředna / Brána** | — | Asterisk (PJSIP v Dockeru) | Překlad `WS:8088` ↔ `UDP:5060` | Ukončení DTLS / Pass-through |
| **Klasický VoIP** | `6002` | Zoiper 5 | Klasický SIP (`UDP:5060`) + RTP | Nešifrované RTP |

### 3.2 Implementace WebRTC klienta a řízení kodeků (`index.html`)

Webový klient je navržen tak, aby umožňoval za běhu volit testovaný zvukový kodek přímo v uživatelském rozhraní (**Opus**, **G.711 μ-law / PCMU** nebo **G.711 A-law / PCMA**) a v reálném čase sbíral telemetrická data spojení. Vzhledem k lokálnímu běhu v rámci jednoho stroje je v konfiguraci `RTCPeerConnection` záměrně vypnuto dotazování externích STUN/TURN serverů (`iceServers: []`).

#### Klientské filtrování SDP (`onlyCodec`)

Aby bylo zaručeno vyjednání přesně zvoleného kodeku bez nutnosti neustálého přepisování konfigurace ústředny, zachycuje aplikace událost `sdp` knihovny JsSIP těsně před odesláním či zpracováním popisu relace. Funkce `onlyCodec(sdp, codec)` parsuje mediální sekci `m=audio` a provádí následující úpravy:

1. Vyhledá v atributech `a=rtpmap:<PT> <kodek>` čísla užitečného zatížení (*Payload Type*) odpovídající zvolenému kodeku (`opus` nebo `PCMU`) a zachová také signalizaci DTMF (`telephone-event`).
2. Přepíše hlavičku `m=audio <port> <proto> <PT...>` tak, aby obsahovala výhradně povolená čísla *Payload Type*.
3. Odstraní všechny řádky `a=rtpmap`, `a=fmtp` a `a=rtcp-fb` náležející ostatním nechtěným kodekům.

```javascript
// Ponechá v audio části SDP jen zvolený kodek (a DTMF telephone-event)
function onlyCodec(sdp, codec) {
  return sdp.split(/(?=^m=)/m).map(part => {
    if (!part.startsWith('m=audio')) return part;
    const maps = [...part.matchAll(/^a=rtpmap:(\d+) ([^\/\r\n]+)/gm)];
    const wanted = maps.filter(m => m[2].toLowerCase() === codec.toLowerCase()).map(m => m[1]);
    if (!wanted.length) { log('POZOR: v SDP chybí kodek ' + codec); return part; }
    const keep = new Set([...wanted, ...maps.filter(m => m[2] === 'telephone-event').map(m => m[1])]);
    return part
      .replace(/^(m=audio \d+ \S+)[^\r\n]*/, (_, head) => head + ' ' + [...keep].join(' '))
      .replace(/^a=(?:rtpmap|fmtp|rtcp-fb):(\d+)[^\r\n]*\r?\n/gm, (line, pt) => keep.has(pt) ? line : '');
  }).join('');
}
```

#### Konfigurace ústředny Asterisk (`pjsip.conf`)

Na straně ústředny Asterisk jsou pro koncový bod `6001` povoleny oba testované kodeky (`allow=opus` i `allow=ulaw`) společně s podporou WebRTC:

```ini
[6001]
type=endpoint
context=default
transport=transport-ws
webrtc=yes
disallow=all
allow=opus,ulaw
auth=6001
aors=6001
```

* **`transport=transport-ws`** – Povoluje příjem SIP signalizace přes integrovaný WebSocket server Asterisku na portu `8088`.
* **`webrtc=yes`** – Aktivuje podporu ICE (`ice_support=yes`), šifrování DTLS-SRTP (`media_encryption=dtls`, `dtls_auto_generate_cert=yes`), multiplexování RTP/RTCP (`rtcp_mux=yes`) a rozšířené atributy SDP.
* **`allow=opus,ulaw`** – Povoluje oba testované kodeky; konkrétní výběr pro daný hovor řídí webový klient pomocí funkce `onlyCodec()`. Při shodném nastavení na lince `6002` (Zoiper 5) ústředna přeposílá mediální proud přímo (*pass-through*) bez transkódování.

### 3.3 Telemetrie WebRTC a metodika měření (Varianta 3)

?> **Metodika ověření varianty 3:** Po navázání hovoru (`accepted`) spouští klient časovač (`setInterval` s periodou **1 000 ms**), který dotazuje rozhraní `RTCPeerConnection.getStats()`. Ze statistik typu `outbound-rtp`, `inbound-rtp`, `remote-inbound-rtp` a `codec` vypočítává okamžitý datový tok v obou směrech, ztrátovost paketů, jitter a zpoždění (RTT). Výsledky lze po skončení hovoru exportovat do souboru CSV.

Struktura exportovaného CSV souboru (oddělovač středník `;`) obsahuje 15 telemetrických parametrů:

| Sloupec CSV | Význam a jednotka | Zdroj ve WebRTC `getStats()` |
| :--- | :--- | :--- |
| `cas` | Časové razítko vzorku (ISO 8601) | Systémový čas prohlížeče (`Date.toISOString()`) |
| `prohlizec` | Identifikace prohlížeče (`Chrome` / `Firefox`) | Parsování `navigator.userAgent` |
| `volba` | Kodek vybraný uživatelem (`opus` / `PCMU`) | Hodnota prvku `<select id="codec">` |
| `cil` | Volaná nebo volající pobočka (např. `6002`) | `session.remote_identity.uri.user` |
| `kodek_tx` / `pt_tx` | Skutečný odchozí MIME typ kodeku a Payload Type | `outbound-rtp` → `codecId` (`mimeType`, `payloadType`) |
| `kodek_rx` / `pt_rx` | Skutečný příchozí MIME typ kodeku a Payload Type | `inbound-rtp` → `codecId` (`mimeType`, `payloadType`) |
| `kbps_tx` / `kbps_rx` | Odchozí a příchozí datový tok [kbit/s] | Diference `bytesSent` / `bytesReceived` za Δt |
| `paketu_tx` / `paketu_rx` | Kumulativní počet odeslaných a přijatých paketů | `packetsSent`, `packetsReceived` |
| `ztraceno_rx` | Kumulativní počet ztracených příchozích paketů | `inbound-rtp.packetsLost` |
| `jitter_ms` | Rozptyl zpoždění příchozího toku [ms] | `inbound-rtp.jitter * 1000` |
| `rtt_ms` | Zpoždění tam a zpět (Round-Trip Time) [ms] | `remote-inbound-rtp.roundTripTime * 1000` |

#### Testovací matice scénářů T1–T4

Pro každou ze čtyř testovacích kombinací byl uskutečněn hlasový hovor z webového klienta (linka `6001`) na softwarový telefon Zoiper 5 (linka `6002`), přičemž souběžně probíhalo zachytávání síťových paketů do souboru **PCAP** pro analýzu v nástroji Wireshark:

| ID scénáře | Webový prohlížeč (`6001`) | Volba v klientovi (`onlyCodec`) | Očekávaný Payload Type (PT) | Očekávaný datový tok |
| :--- | :--- | :--- | :--- | :--- |
| **T1** | Google Chrome | **Opus** (`opus`) | Dynamický (typicky `111`) | Variabilní (VBR, cca 24–40 kbit/s) |
| **T2** | Google Chrome | **G.711 μ-law** (`PCMU`) | Statický (`0`) | Konstantní (64 kbit/s) |
| **T3** | Mozilla Firefox | **Opus** (`opus`) | Dynamický (typicky `109` / `111`) | Variabilní (VBR, cca 24–40 kbit/s) |
| **T4** | Mozilla Firefox | **G.711 μ-law** (`PCMU`) | Statický (`0`) | Konstantní (64 kbit/s) |