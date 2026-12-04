## 4. Testy a vyhodnocení měření

### 4.1 Souhrnná analýza datových toků a statistika

Následující tabulka shrnuje naměřené parametry na WebRTC větvi (linka `6001`) ve všech čtyřech testovacích scénářích (**T1–T4**) získané z exportů rozhraní `RTCPeerConnection.getStats()`. Hodnoty datového toku `kbps_tx` (odesílání z prohlížeče) a `kbps_rx` (příjem do prohlížeče) představují čisté užitečné zatížení (*payload*) bez režie protokolových hlaviček.

Odhad celkového datového toku na síťové vrstvě (IP) vychází z paketizace **50 paketů/s** (interval 20 ms) a režie **50 B na paket** (20 B IPv4 + 8 B UDP + 12 B RTP + 10 B SRTP autentizační značka), což představuje dodatečnou režii přibližně **20,0 kbit/s** v každém směru.

| Scénář | Prohlížeč × Kodek | Payload Type (TX / RX) | Průměrný tok TX (čistý / IP) | Průměrný tok RX (čistý / IP) | Ztráta paketů | Poznámka k chování toku |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **T1** | Chrome × **Opus** | `107` / `111` (dynamický) | 26,2 kbit/s (~46,2 kbit/s) | 20,4 kbit/s (~40,4 kbit/s) | 0,0 % | Variabilní (VBR): 14–33 kbit/s dle řečové aktivity |
| **T2** | Chrome × **G.711 PCMU** | `0` / `0` (statický) | 64,0 kbit/s (~84,0 kbit/s) | 64,0 kbit/s (~84,0 kbit/s) | 0,0 % | Konstantní datový tok (CBR), Mean Delta 20,00 ms |
| **T3** | Firefox × **Opus** | `109` / `109` (dynamický) | 22,3 kbit/s (~42,3 kbit/s) | 17,8 kbit/s (~37,8 kbit/s) | 0,0 % | Pokles až na 1,2 kbit/s při tichu (DTX / komfortní šum) |
| **T4** | Firefox × **G.711 PCMU** | `0` / `0` (statický) | 63,5 kbit/s (~83,5 kbit/s) | 63,9 kbit/s (~83,9 kbit/s) | 0,0 % | Konstantní datový tok (CBR), Mean Delta 20,00 ms |

![Obrázek 1 – Průběh datových toků T1–T4](img/graf.png)
> **Obrázek 1 (Průběh datových toků T1–T4):** Časový průběh odchozího (`kbps_tx`) a příchozího (`kbps_rx`) datového toku pro všechny čtyři testované kombinace prohlížečů a kodeků (vykresleno z exportů `getStats()`).

---

### 4.2 Důkazy ze síťové analýzy (Wireshark)

#### T1: Google Chrome × Opus

V prvním scénáři inicioval spojení prohlížeč Google Chrome (linka `6001`) s výběrem kodeku **Opus** v rozhraní webového klienta (funkce `onlyCodec()` odstranila ze SDP ostatní zvukové kodeky). Analýza SDP hlavičky v SIP zprávě `INVITE` potvrzuje, že prohlížeč nabízí širokopásmový zvuk se vzorkovací frekvencí **48 000 Hz** a dvěma audio kanály (`a=rtpmap:107 opus/48000/2`), přičemž v aktivním RTP streamu na straně brány je použit dynamický typ užitečného zatížení **111** (`RTPType-111 / opus`).

Průměrný čistý datový tok činil **26,2 kbit/s** (`tx`) a **20,4 kbit/s** (`rx`). Kodek Opus dynamicky měnil bitovou rychlost podle aktuální řečové aktivity od **14 kbit/s** (pauzy v řeči) až po **33 kbit/s** (aktivní řeč).

![Obrázek 2 – T1: SDP INVITE ve Wiresharku](img/t1-chrome-opus-sdp.png)
> **Obrázek 2 (T1 – SDP INVITE):** Detail atributu `a=rtpmap:107 opus/48000/2` zachycený ve Wiresharku, dokládající vyjednávání širokopásmového kodeku Opus (48 kHz, stereo) v prohlížeči Google Chrome.

![Obrázek 3 – T1: RTP Streams ve Wiresharku](img/t1-chrome-opus-rtp.png)
> **Obrázek 3 (T1 – RTP Streams):** Analýza RTP toků mezi hostitelem (`172.18.0.1`) a kontejnerem Asterisk (`172.18.0.3`) potvrzující přenos médií s payloadem `opus / RTPType-111`.

---

#### T2: Google Chrome × G.711 PCMU

Ve druhém testu byl v rozhraní webového klienta zvolen standardní úzkopásmový kodek **G.711 μ-law (`PCMU`)**, čímž funkce `onlyCodec()` omezila SDP nabídku výhradně na statický formát **0** (`a=rtpmap:0 PCMU/8000`) se vzorkovací frekvencí **8 000 Hz**.

Naměřený datový tok vykazuje konstantní hodnotu **64,0 kbit/s** v obou směrech bez ohledu na přítomnost řeči. Z přehledu RTP streamů v souboru `T2.pcap` je patrné nulové procento ztracených paketů (`0 (0.0%)`) a průměrný rozestup paketů (*Mean Delta*) přesně **20,00 ms**. Krátkodobý výkyv příjmu kolem 28. sekundy (pokles na **48,7 kbit/s** a následný skok na **81,4 kbit/s**) odpovídá dočasnému pozdržení paketů v přijímacím bufferu a jejich opožděnému doručení v následujícím vzorkovacím okně bez reálné ztráty dat.

![Obrázek 4 – T2: SDP INVITE ve Wiresharku](img/t2-chrome-pcmu-sdp.png)
> **Obrázek 4 (T2 – SDP INVITE):** Záznam ze Wiresharku potvrzující přítomnost statického kodeku `a=rtpmap:0 PCMU/8000` (G.711 μ-law, vzorkování 8 kHz) v SDP nabídce prohlížeče Chrome.

![Obrázek 5 – T2.pcap: RTP Streams ve Wiresharku](img/t2-chrome-pcmu-rtp.png)
> **Obrázek 5 (T2.pcap – RTP Streams):** Statistika RTP toků pro scénář Chrome × PCMU s payloadem `g711U`, nulovou ztrátou paketů a středním intervalem mezi pakety `20,00 ms`.

---

#### T3: Mozilla Firefox × Opus

Třetí scénář ověřuje chování prohlížeče Mozilla Firefox při volbě kodeku **Opus**. Z výpisu RTP streamů vyplývá, že implementace WebRTC v jádře Gecko přiřazuje kodeku Opus dynamický typ užitečného zatížení **109** (`RTPType-109 / opus`), na rozdíl od prohlížeče Google Chrome, který v testu T1 využíval PT 107 / 111.

Během 65sekundového hovoru dosáhl průměrný datový tok **22,3 kbit/s** (`tx`) a **17,8 kbit/s** (`rx`) při nulové ztrátovosti paketů (`0 (0.0%)`). Výrazný pokles příjmu na **1,2 kbit/s** v 17. sekundě při zachování plného počtu **50 paketů/s** dokládá schopnost enkodéru Opus komprimovat tiché pasáže do minimálních rámců (komfortní šum / *CNG*).

![Obrázek 6 – T3: RTP Streams ve Wiresharku](img/t3-firefox-opus-rtp.png)
> **Obrázek 6 (T3 – RTP Streams):** Analýza RTP provozu v prohlížeči Mozilla Firefox s kodekem Opus (dynamický Payload Type `109`) a 0 % ztracených paketů.

---

#### T4: Mozilla Firefox × G.711 PCMU

Poslední kombinace ověřuje provoz prohlížeče Mozilla Firefox s kodekem **G.711 μ-law (`PCMU`)**. Jak dokládá přehled RTP streamů ze souboru `T4.pcap`, komunikace probíhá se statickým payloadem `g711U` (PT **0**) s nulovou ztrátou paketů (`0 (0.0%)`) a stabilním datovým tokem **63,5 kbit/s** (`tx`) a **63,9 kbit/s** (`rx`).

Jednorázový pokles odesílání na **49,1 kbit/s** v 35. sekundě je způsoben mírným časovým posunem na hranici jednosekundového vzorkovacího okna časovače `getStats()`, nikoliv ztrátou paketů na síťové vrstvě.

![Obrázek 7 – T4.pcap: RTP Streams ve Wiresharku](img/t4-firefox-pcmu-rtp.png)
> **Obrázek 7 (T4.pcap – RTP Streams):** Statistika RTP toků pro scénář Firefox × PCMU potvrzující bezchybný přenos úzkopásmového hlasu (`g711U`) s nulovou ztrátou paketů.