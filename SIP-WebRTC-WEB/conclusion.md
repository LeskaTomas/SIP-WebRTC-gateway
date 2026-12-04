## 5. Vlastní názor na téma a vlastní přínos

### 5.1 Pohled na řešenou problematiku

Propojení prostředí WebRTC a klasických SIP ústředen se v praxi ukazuje jako funkční cesta, jak zpřístupnit hlasovou komunikaci přímo z webového prohlížeče bez nutnosti instalace dedikovaných softwarových klientů. Z provedených testů je ale zřejmé, že hlavním úskalím není samotný přenos hlasu, nýbrž odlišný přístup obou standardů ke správě relací, šifrování a vyjednávání kodeků.

Zatímco klasický SIP v lokální síti funguje s minimální konfigurací a nešifrovaným RTP, WebRTC vynucuje zabezpečení DTLS-SRTP a mechanismus ICE. Pokud brána (v našem případě Asterisk PJSIP) tyto rozdíly korektně neukončí a nepřeloží, hovor nelze navázat vůbec nebo skončí jednosměrným přenosem zvuku. Z hlediska volby kodeku vychází pro webové klienty lépe **Opus**, který dokáže přizpůsobit datový tok aktuální řečové aktivitě a šetřit šířku pásma. Kodek **G.711 (PCMU)** je naopak vhodný spíše jako záložní volba pro zajištění zpětné kompatibility se staršími VoIP zařízeními bez nutnosti zatěžovat ústřednu transkódováním.

### 5.2 Vlastní přínos realizovaného řešení

V rámci řešení projektu byly vytvořeny a ověřeny následující konkrétní součásti:

* **Klientské řízení vyjednávání kodeků (`onlyCodec`):** Do webového klienta v JavaScriptu byla doplněna funkce, která před odesláním či přijetím SDP nabídky profiltruje mediální sekci `m=audio` a ponechá v ní pouze zvolený kodek (Opus, PCMU nebo PCMA) a signalizaci DTMF. Díky tomu lze chování jednotlivých kodeků testovat přímo z uživatelského rozhraní bez nutnosti opakovaně měnit konfiguraci ústředny.
* **Integrovaný sběr telemetrie WebRTC:** Klient byl rozšířen o periodické dotazování rozhraní `RTCPeerConnection.getStats()` v jednosekundovém intervalu a automatický export 15 sledovaných metrik (datové toky TX/RX, Payload Type, ztrátovost, jitter, RTT) do formátu CSV pro následné zpracování a vykreslení grafů.
* **Experimentální ověření kombinací prohlížeč × kodek:** Na kontejnerizovaném prostředí s ústřednou Asterisk byly prakticky otestovány rozdíly v implementaci WebRTC mezi prohlížeči Google Chrome a Mozilla Firefox (např. odlišné mapování dynamického Payload Type `107`/`111` oproti `109` nebo chování při tichých pasážích).

---

## 6. Závěr

Cílem práce bylo navrhnout, zprovoznit a experimentálně ověřit SIP–WebRTC komunikační bránu postavenou na ústředně Asterisk (PJSIP) v prostředí Docker a otestovat přenos hlasu *end-to-end* mezi webovým klientem (linka `6001`) a klasickým SIP telefonem Zoiper 5 (linka `6002`) ve čtyřech kombinacích prohlížečů (**Chrome**, **Firefox**) a kodeků (**Opus**, **G.711 PCMU**).

Provedená měření ze statistik WebRTC i analýza síťového provozu v nástroji Wireshark potvrdily plnou funkčnost obousměrného přenosu hlasu ve všech čtyřech scénářích s nulovou ztrátovostí paketů:

* U kodeku **Opus** se potvrdil proměnlivý datový tok (průměrně 22,3–26,2 kbit/s při odesílání a 17,8–20,4 kbit/s při příjmu) a dynamické přiřazování *Payload Type* podle použitého prohlížeče (`107`/`111` v Chrome, `109` ve Firefoxu).
* U kodeku **G.711 μ-law (PCMU)** byl ověřen stabilní konstantní datový tok kolem **64 kbit/s** v obou směrech se statickým *Payload Type* `0` a pravidelnou paketizací po **20 ms**.

Kompletní zdrojové kódy webového klienta, konfigurační soubory ústředny i naměřené datové sady jsou uloženy v repozitáři [LeskaTomas/SIP-WebRTC-gateway](https://github.com/LeskaTomas/SIP-WebRTC-gateway).

---

## 7. Reference

1. **ROSENBERG, J. et al.** *SIP: Session Initiation Protocol* [online]. RFC 3261. IETF, 2002 [cit. 2026-12-04]. Dostupné z: https://datatracker.ietf.org/doc/html/rfc3261
2. **MCGREW, D.; RESCORLA, E.** *Datagram Transport Layer Security (DTLS) Extension to Establish Keys for the Secure Real-time Transport Protocol (SRTP)* [online]. RFC 5764. IETF, 2010 [cit. 2026-12-04]. Dostupné z: https://datatracker.ietf.org/doc/html/rfc5764
3. **VALIN, J.-M.; VOS, K.; TERRIBERRY, T.** *Definition of the Opus Audio Codec* [online]. RFC 6716. IETF, 2012 [cit. 2026-12-04]. Dostupné z: https://datatracker.ietf.org/doc/html/rfc6716
4. **BAZ CASTILLO, I.; MILLAN VILCHES, J.; CAUICH, V.** *The WebSocket Protocol as a Transport for the Session Initiation Protocol (SIP)* [online]. RFC 7118. IETF, 2014 [cit. 2026-12-04]. Dostupné z: https://datatracker.ietf.org/doc/html/rfc7118
5. **SANGOMA TECHNOLOGIES.** *Asterisk Documentation – Configuring res_pjsip for WebRTC* [online]. [cit. 2026-12-04]. Dostupné z: https://docs.asterisk.org/
6. **MILLÁN, J. L.** *JsSIP – The JavaScript SIP Library Documentation* [online]. [cit. 2026-12-04]. Dostupné z: https://jssip.net/documentation/