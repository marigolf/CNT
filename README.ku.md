# Klîenta Sermaseyê ya CNT

[English](README.md) · [Türkçe](README.tr.md) · **Kurdî (Kurmancî)**

**CNT** klîenteke nefermî ya aliyê sêyemîn a Flutterê ye ji bo **Yeolpumta (YPT)**.

> **Nîşeya Nepenîtiyê:** Sepan bi awayekî asayî navên bikarhêner û damezrînerên koman li ser dîmenderê nîşan dide; di dîmenên jêrîn de, ji bo parastina nepenîtî û mahremiyeta kesane hemû nav hatine sansûrkirin.

---

## Dîmenên Dîmenderê

### Demjimêra Xwendinê
![Demjimêra Xwendinê ya CNT](docs/screenshots/timer.png)

### Statîstîkên Rojane û Rêzbendiya Kategoriyê
![Statîstîkên CNT](docs/screenshots/stats.png)

### Komên Xwendinê (Gerrîn, Lêgerîn û Afirandin)
![Komên CNT](docs/screenshots/groups.png)

### Hûrguliyên Endamê û Dîroka Xwendinê
![Hûrguliyên Endamê yên CNT](docs/screenshots/member_detail.png)

---

## Taybetmendî

- **Hesab û Têketin**
  - Têketina bi e-name + şîfre û têketina bixweber bi JWT ya herêmî (`shared_preferences`)
  - Afirandina hesabê di nav sepanê de bi 3 gavan (koda e-nameyê, kontrola şîfreyê, bernavkê herî zêde 60 bayt, hilbijartina kategoriyê)
  - Nûkirina şîfreyê di nav sepanê de bi koda piştrastkirinê
  - Jêbirina hesabê bi awayekî mayînde digel pencereya erêkirinê
- **Demjimêra Xwendinê û Statîstîk**
  - Destpêkirin û sekinandina demjimêrê li gorî dersan
  - Dema xwendinê ya îro, dirêjtirîn rûniştin, dema zêdekirî, belavbûna dersan û rêzbendiya rojane
- **Komên Xwendinê û Endam**
  - Gerrîn, lêgerîn, tevlîbûn û derketina ji koman
  - Piştgiriya komên bi şîfre û komên bi erêkirinê (pirsên dînamîk û rêzika bernavkê)
  - Afirandina komên nû (piştrastkirina nav, kategorî, daxuyanî/rêzik, saeta armancê, sînorê endaman, şîfreya vebijarkî, erêkirin û pirsên taybet)
  - Rewşa zindî ya endaman, demên rojane/heftane/mehane, dîroka rojane ya mehan û şandina hişyariyê (Nudge)
- **Sohbeta Komê**
  - Peyamên nivîsê û wêneyan, bersivdayîn, reaksiyonên emojiyê, jêbirina peyamên xwe û nîşana xala sor a peyamên nexwendî
- **Entegrasyona Sermaseya Windowsê**
  - Xebata paşxaneyê di sîniya pergalê de dema biçûkkirin an girtinê
  - Vebûna bixweber di destpêka Windowsê de
  - Agahdariyên sermaseyê yên Windowsê ji bo agahdarî û peyamên nexwendî
  - Paqijkirina herêmî ya agahdariyan û menuya **`(i)` Agahî û Mîheng** (e-nameya têkiliyê, zimanê TR/KU/EN, mîhengên paşxane/agahdarî, jêbirina hesabê)
  - Piştgiriya pirzimanî: **Kurdî (Kurmancî)**, **Türkçe**, **English**

---

## Agahdariya Girîng

- **CNT** **klîenta aliyê sêyemîn a Yeolpumta (YPT)** ye û tu têkiliya wê ya fermî bi Pallo Inc. an xwediyên mafên YPT re tune ye.
- Ji bo bikaranîna kesane hatiye çêkirin û bi `pi.tgclab.com` / `picf.tgclab.com` re têkilî datîne.
- Ji ber kêmasiyên teknîkî yên li aliyê serverê, hûn dikarin kesên din (amûrên mobîl) bi serkeftî hişyar bikin; lê amûrên mobîl an ev klîenta CNT nikarin agahdariya hişyariyê ji we re bişînin.
- Têkilî: `forcnt.clone414@slmail.me` (di menuya `(i)` de bi bişkoja kopîkirinê re heye).

---

## Daxistin (Windows)

Pakêta sazkirinê ya yek-pelî (`CNT-Desktop-Setup.exe`) ji rûpela [GitHub Releases](https://github.com/marigolf/CNT/releases/latest) daxînin.

---

## Avakirin û Testkirina ji Çavkaniyê

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build windows --release
```

## Lîsans

[MIT](LICENSE)
