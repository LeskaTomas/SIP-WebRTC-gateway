# SIP–WebRTC Gateway

> **Projektová technická dokumentace • Varianta 3**  
> **Kombinace:** Prohlížeč (Chrome / Firefox) × Kodek (Opus / G.711) k ověření end-to-end  
> **Zdrojový repozitář:** [LeskaTomas/SIP-WebRTC-gateway](https://github.com/LeskaTomas/SIP-WebRTC-gateway)

---

## 1. Úvod

Cílem tohoto projektu je návrh, realizace a experimentální ověření komunikační brány propojující moderní webové prostředí založené na technologii **WebRTC** (*Web Real-Time Communication*) s klasickou IP telefonií postavenou na protokolu **SIP** (*Session Initiation Protocol*).

Práce je zaměřena na **variantu 3**, která zkoumá kombinaci dvou hlavních webových prohlížečů (**Google Chrome** a **Mozilla Firefox**) a dvou klíčových zvukových kodeků (**Opus** a **G.711 $\mu$-law / PCMU**) za účelem ověření plnohodnotného přenosu hlasu *end-to-end* mezi webovým klientem a standardním softwarovým VoIP telefonem.

Ověření funkčnosti není postaveno pouze na subjektivním poslechu, nýbrž na objektivní analýze síťového provozu (soubory PCAP v nástroji Wireshark) a telemetrických statistik z rozhraní WebRTC (`getStats()` / CSV exporty). Hlavními sledovanými aspekty jsou:

* **Vyjednávání parametrů relace:** Korektní průběh mechanismu *SDP offer/answer* (RFC 3264).
* **Mapování kodeků:** Přiřazení dynamických a statických typů užitečného zatížení (*Payload Type*).
* **Průchod médií:** Přenos hlasového proudu bez nežádoucího transkódování na pobočkové ústředně (PBX).
* **Stabilita přenosu:** Analýza datového toku (bitrate), ztrátovosti paketů (*packet loss*) a rozptylu zpoždění (*jitter*).

---

## 2. Současný stav

Tradiční VoIP systémy využívají pro signalizaci protokol **SIP** (RFC 3261) nad transportními protokoly **UDP** či **TCP** a pro přenos hlasu nešifrovaný protokol **RTP** (RFC 3550) s úzkopásmovými kodeky. Mezi nimi dominuje standard **ITU-T G.711** s pevnou vzorkovací frekvencí $8\text{ kHz}$ a konstantním datovým tokem $64\text{ kbit/s}$ (bez započtení režie síťových hlaviček).

Oproti tomu technologie **WebRTC** přináší přímou multimediální komunikaci do webových prohlížečů bez nutnosti instalace zásuvných modulů, klade však přísné požadavky na bezpečnost a průchod překladem síťových adres (NAT).

### Klíčové architektonické rozdíly

SIP–WebRTC brána musí při propojení obou světů překlenout čtyři zásadní technologické rozdíly:

* **Signalizační transport:** Webový prohlížeč z bezpečnostních důvodů nemůže otevírat surové UDP/TCP sokety pro SIP. Zprávy SIP proto zapouzdřuje do protokolu **WebSocket** (`WS` / `WSS`) dle standardu **RFC 7118**.
* **Zabezpečení médií:** WebRTC povinně vyžaduje šifrování a autentizaci mediálního proudu pomocí protokolu **SRTP** (RFC 3711) s výměnou klíčů přes **DTLS-SRTP** (RFC 5764). Běžné SIP koncové body naproti tomu často pracují s nešifrovaným RTP.
* **Průchod NAT a firewally:** Pro navázání přímého spojení přes překlady adres využívá WebRTC rámec **ICE** (*Interactive Connectivity Establishment*, RFC 8445) společně s protokoly **STUN** a **TURN**, což výrazně rozšiřuje strukturu SDP popisu relace o tzv. *ICE kandidáty*.
* **Odlišná preference kodeků:** Nativním a preferovaným zvukovým kodekem WebRTC je širokopásmový adaptivní kodek **Opus** (RFC 6716), zatímco starší SIP zařízení a brány vyžadují podporu úzkopásmového kodeku **G.711** (PCMU / PCMA).

| Vlastnost | Tradiční VoIP (SIP) | WebRTC |
| :--- | :--- | :--- |
| **Signalizační transport** | UDP / TCP / TLS (RFC 3261) | WebSocket – `WS` / `WSS` (RFC 7118) |
| **Přenos médií** | RTP (zpravidla nešifrované) | Povinně šifrované SRTP (DTLS-SRTP) |
| **Průchod NAT** | SIP ALG, STUN, statické přesměrování | ICE (STUN + TURN) |
| **Preferovaný audio kodek** | G.711 (PCMU / PCMA), G.729 | Opus (povinný), G.711 (povinný) |