# Casters of Azeroth

> Voorheen **CasterKit**. Vanaf 0.5.0 zitten de questlijst, slimme questroute, GPS, pijl en route op de wereldkaart in de aparte add-on **Roads of Azeroth**; je instellingen gaan vanzelf mee. `/coa` en `/ck` werken allebei. Werkt samen met **Scrum of Azeroth**.

Caster-interface voor **WoW Forever** (client `_forever_`, interface 16001), gemaakt door **DinX**.
Werkt op een kale installatie, zonder ElvUI of Bartender4.

## Wat het doet

- **Actiebalken in één kader**: 1 tot 4 rijen onder elkaar, platte stijl, cooldowns met teller,
  rood buiten bereik, blauw bij te weinig mana. De gewone Blizzard-sneltoetsen blijven werken.
  De balken volgen de optie **Mouseover Cast** van het spel (Opties > Combat): een balktoets cast op wie onder de muis staat,
  op niets op je doelwit. Schakelaar "Mouseover Cast: balktoetsen casten op wie onder de muis staat"; in een gevecht volgt
  een wijziging pas na het gevecht. Nog niet nagekeken in WoW Forever.
- **Eigen spreukenboek**: `/coa book` (of `/coa spellbook`, `/coa spells`), een sneltoets "Open the spellbook", de knop
  "Het spreukenboek openen" (Algemeen) of, als je dat aanvinkt, je spreukenboektoets (P). Een venster dat je versleept en groter
  maakt (meer spreuken, tekst even groot), met tabs per lijn, zoeken, passieve en latere spreuken gedimd ("Te leren op level N",
  te verbergen). Klik = casten, slepen = op een balk zetten. Opent, sluit en scrolt alleen buiten een gevecht.
- **Rotatiehulp**: de knop die je nu best indrukt licht op (goud), de volgende zwak (geel),
  procs paars, defensief blauw. Plus een hintblokje boven de balken. AoE-modus via `/ck aoe`.
- **Racials**: Read Leyline bij weinig mana, Walk on Air bij vallen, ontsnap-racials als je vastzit,
  burst-racials (Berserking, Blood Fury, Eureka!) tijdens gevechten.
- **Levelen**: XP-balk met XP/uur, tijd tot level en kills tot level; in de tooltip van een vijand
  hoeveel kills je nog nodig hebt (gemeten of geschat); meldingen voor trainer en talentpunten;
  grijs verkopen en herstellen bij een verkoper.
- **Mage**: tellers voor conjured water, food en mana gems (klik = bijmaken), één klik eten en drinken,
  herinnering voor armor en Arcane Intellect, tip voor beter water bij de innkeeper.
- **Warlock, Druid, Shaman, Holy Paladin** (beta, nog niet in het spel getest): eigen prioriteiten volgens de
  leveling-gidsen, met buffs, demon of totems en healen in een groep.
- **Shaman-totembalk**: zit nu in de aparte add-on **Totems of Azeroth** (knoppen per element, sets, Call of the Elements,
  Totemic Recall en Call, Ghost Wolf, de set-editor). Is die geladen, dan stelt de rotatiehulp de totems van je actieve set voor;
  zonder valt ze terug op een eenvoudige ingebouwde lijst van totems.
- **Priest**: Shadow-rotatie (Shadow Word: Pain, Devouring Plague, Vampiric Embrace, Mind Blast, Shadow Word: Death,
  Mind Flay); Holy en Discipline healen in een groep (Renew, Flash Heal, Greater Heal, Prayer of Healing,
  Circle of Healing, Prayer of Mending, schild op de tank; Discipline ook Penance en Pain Suppression) en doen solo
  schade met Smite; schild, heal en Psychic Scream wanneer het nodig is;
  Night Elf: Starshards en Elune's Grace; herinnering voor Inner Fire, Fortitude, Shadow Protection en Divine Spirit.
- **Razer Naga**: zit nu in de aparte add-on **Nagas of Azeroth** (zijplaat, Naga-balk, testscherm, Naga-kaart).
  Is die geladen, dan toont de rotatiehint de Naga-toets van de voorgestelde spreuk en licht die knop op. `/coa naga` stuurt door naar `/naga test`.
- **Micromenu en tassen** samen in één paneel, met vrije tasplaatsen.
- **Een item vastzetten**: Ctrl+Alt-klik in de tassen zet een hangslotje op het item (per item-ID en per karakter).
  Het wordt nooit rommel, en bij een verkoper, het handelsvenster, de brievenbus en het veilinghuis ligt er een afdekking over
  die de klikken opvangt. Vernietigen wordt tegengehouden: het item gaat terug, ook met het tasvenster uit.
  Grenzen: Blizzards eigen tasvensters krijgen geen afdekking (alleen de bescherming tegen vernietigen), en Mail of Azeroth
  houdt nog geen rekening met vastgezette items. (Gewoon Ctrl-klik is Blizzards paskamer.)
- **Eén UI-schaal voor alle Addons of Azeroth** (Algemeen): de schuif "UI-schaal (alle Addons of Azeroth)", 60% tot 150% in stappen van 5%,
  zoals de UI-schaal van ElvUI. Toegepast als je de schuif loslaat; vensters blijven op hun plek. Balken en frames waarmee je cast,
  schalen pas na een gevecht. Niet geschaald: Blizzards vensters, de minimapknop, kaartspelden en het chatpaneel van Casters.
  Stond een addon uit terwijl je de schaal veranderde, sleep zijn vensters dan één keer terug.
- **Lettertype**: standaard Roboto met een zachte schaduw (instelbaar).
- **Instellingen**: `/coa` (of `/ck`) of de minimapknop. Rechtsklik op de minimapknop = kaders verslepen.

## Binnen de regels

Alleen de officiële addon-API. Casters of Azeroth toont informatie en laat knoppen oplichten,
maar cast nooit zelf iets, verstuurt geen chatberichten en werkt niet met externe programma's.

## Structuur

| Bestand | Inhoud |
|---|---|
| `Core.lua` | instellingen, events, spreuk-, aura- en tashulpen, class-register, `/ck` |
| `Style.lua` | platte stijl (randen, iconen, knoppen) |
| `Bars.lua` | actiebalken (LibActionButton), sneltoetsen, Blizzard-balken verbergen |
| `MicroMenu.lua` | micromenu en tassen in één paneel |
| `Spellbook.lua` | eigen spreukenboek: venster, tabs, zoeken, casten en slepen |
| `Rotation.lua` | rotatiemotor, racials, glow op knoppen, hintblokje |
| `Leveling.lua` | XP-balk, tooltip "kills tot level", herinneringen, verkoper |
| `Classes/Mage.lua` | Frost/Fire/Arcane-prioriteiten, conjured food/water, buffs |
| `Classes/Priest.lua` | Shadow/Discipline/Holy-prioriteiten, DoT-tijden, buffs |
| `Classes/Warlock.lua` | beta: Affliction/Demonology/Destruction, demon, Life Tap, healthstone |
| `Classes/Druid.lua` | beta: Balance/Restoration, Mark of the Wild, Thorns |
| `Classes/Shaman.lua` | beta: Enhancement/Elemental/Restoration, totems, shields, wapen-imbue |
| `Classes/Paladin.lua` | beta: Holy (heal in groep, seals en Judgement solo), aura's, blessings |
| `Map.lua` | wereldkaart: coördinaten, vervagen tijdens lopen, vlak kader, coördinaten op de minimap |
| `Config.lua` | instellingenvenster, minimapknop |

Een nieuwe class toevoegen: maak `Classes/<Class>.lua` met `CK:RegisterClass("TOKEN", { defaultSpec, specs, specOrder })`
en zet het in `CastersOfAzeroth.toc`.

## Bibliotheken

`libs/` bevat LibStub (public domain), CallbackHandler-1.0, LibActionButton-1.0 en LibButtonGlow-1.0
(BSD-licentie, auteursvermelding in de bestanden zelf).
