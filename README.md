# WebRTC gateway (Asterisk + JsSIP)

## Spuštění
1. Zkopírujte `.env.example` na `.env`, nastavte `HOST_IP` (LAN IP počítače) a `SIP_PASSWORD`.
2. `docker compose up --build -d`
3. Konzole Asterisku: `docker compose exec asterisk asterisk -rvvv`

## Bod 1: hovor mezi dvěma klienty
Dva softphony (např. Linphone), ideálně na telefonech ve stejné Wi-Fi:
účet 6002 a 6003, doména = HOST_IP, transport UDP, heslo = SIP_PASSWORD, bez SRTP.
Zavolejte nejdřív 600 (echo), potom z 6002 na 6003.

## Bod 2: hovor z prohlížeče
Na počítači s Dockerem otevřete http://localhost:8080, zadejte heslo, Registrovat.
Zavolejte 600 (echo), potom 6002. Povolte mikrofon, použijte sluchátka.

## Diagnostika (v konzoli Asterisku)
- `pjsip show contacts` – kdo je registrovaný
- `pjsip set logger on` – SIP zprávy a SDP
- `rtp set debug on` – tok RTP
- `pjsip show channelstats` – kodek a statistiky během hovoru
- `core show translation` – dostupné transkódování

## Časté problémy
- Spojeno, ale bez zvuku: špatná HOST_IP nebo firewall blokuje UDP 10000-10100.
- Softphone se neregistruje: firewall blokuje UDP 5060, nebo Wi-Fi izoluje klienty.
- Po změně konfigurace: `docker compose up --build -d --force-recreate`

Konfigurace je určená jen pro testování v místní síti.
