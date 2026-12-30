# Djurkliniken Tassen (Case A)

En SQL Server-databas för en veterinärklinik i Mölndal, byggd och normaliserad till 3NF som en del av kursen (Del 2).

## Så kör du skripten

Projektet kräver SQL Server 2017 eller senare samt SSMS. Kör filerna som administratör i exakt denna ordning:

1. `01_create.sql` – Skapar databasen, alla tabeller, nycklar och index. **OBS:** Skriptet raderar befintliga tabeller först så att det går att köra om från scratch.
2. `02_seed.sql` – Fyller databasen med testdata. Alla datum beräknas dynamiskt utifrån dagens datum.
3. `03_queries.sql` – Innehåller svaren på casets åtta frågor samt tre korta CRUD-exempel.
4. `04_security.sql` – Skapar login, databasanvändare, roller och sätter behörigheter enligt minsta behörighet.

Vill du börja om på nytt är det bara att köra 01–04 i följd igen.

## ER-diagram

```mermaid
erDiagram
    Djuragare ||--o{ Djur : ager
    Djur ||--o{ Besok : har
    Veterinar ||--o{ Besok : genomfor
    Besoksstatus ||--o{ Besok : anger
    Besok ||--o| Journalanteckning : har_journal
    Besok ||--o{ BesokBehandling : inkluderar
    Behandling ||--o{ BesokBehandling : anvands_i
    Veterinar ||--o{ VeterinarSpecialitet : har
    Specialitet ||--o{ VeterinarSpecialitet : tillhor

    Djuragare {
        int DjuragareId PK
        nvarchar Fornamn
        nvarchar Efternamn
        nvarchar Telefon
        nvarchar Epost UK
        nvarchar Adress
    }
    Djur {
        int DjurId PK
        int DjuragareId FK
        nvarchar Namn
        nvarchar Art
        nvarchar Ras "NULL"
        date Fodelsedatum "NULL"
        bit Chipmarkt
        nvarchar Chipnummer "NULL, unik om angivet"
    }
    Veterinar {
        int VeterinarId PK
        nvarchar Fornamn
        nvarchar Efternamn
        nvarchar Legitimationsnummer UK
    }
    Specialitet {
        int SpecialitetId PK
        nvarchar Namn UK
    }
    VeterinarSpecialitet {
        int VeterinarId PK, FK
        int SpecialitetId PK, FK
    }
    Besoksstatus {
        int BesoksstatusId PK
        nvarchar Statusnamn UK
    }
    Besok {
        int BesokId PK
        int DjurId FK
        int VeterinarId FK "UNIQUE med Starttid"
        int BesoksstatusId FK
        datetime2 Starttid
        datetime2 Sluttid "efter Starttid"
    }
    Behandling {
        int BehandlingId PK
        nvarchar Namn UK
        decimal Standardpris
    }
    BesokBehandling {
        int BesokId PK, FK
        int BehandlingId PK, FK
        decimal PrisVidBesok
    }
    Journalanteckning {
        int JournalanteckningId PK
        int BesokId FK, UK
        nvarchar Anteckning
        datetime2 Skapad
    }
```

## Ändringar efter den muntliga redovisningen

| Ändring | Motivering |
|---|---|
| Tog bort `VeterinarId` från `Journalanteckning` | Veterinären kopplas redan till besöket. Att lagra den på två ställen skapar risk för inkonsistent data (t.ex. olika veterinärer på samma besök). |
| Bytte unik sluttid mot `UNIQUE (VeterinarId, Starttid)` | Kravet är att samma veterinär inte ska kunna dubbelbokas på samma starttid. En unik sluttid hade dessutom stoppat två olika veterinärer från att avsluta besök samtidigt. |
| Lade till `CHECK (Sluttid > Starttid)` | Förhindrar ogiltiga bokningar där besöket slutar innan det har börjat. |
| Gjorde `Statusnamn` unikt | Så att samma besöksstatus (t.ex. "Bokad") inte kan läggas in flera gånger. |
| Filtrerat unikt index på `Chipnummer` | Ett vanligt `UNIQUE` i SQL Server tillåter bara ett `NULL`-värde, vilket krockar när flera djur saknar chip. Med ett filtrerat index (`WHERE Chipnummer IS NOT NULL`) gäller uniciteten bara faktiska chipnummer. |
| Lade till `CHECK`-regler för chip och priser | Säkerställer att `Chipmarkt` och `Chipnummer` hänger ihop, och att priser aldrig kan vara negativa. |

## Antaganden och avgränsningar

- Veterinären som genomför besöket är också den som skriver journalen.
- Journalanteckningar skapas bara för genomförda besök (inte för kommande eller avbokade).
- "Totalt betalat" beräknas som summan av `PrisVidBesok` för genomförda besök – själva betalningstransaktionerna modelleras inte i denna version.
- Med "aldrig besökt kliniken" menas djur som saknar genomförda besök.

## Säkerhet

- **Känslig data & GDPR:** Ägarnas kontaktuppgifter (namn, telefon, e-post, adress) är personuppgifter, och journalanteckningarna räknas som känslig verksamhetsdata. All testdata i `02_seed.sql` är helt påhittad.
- **Roller och åtkomst:** Appkontot (`TassenAppUser`) som används för bokning följer principen om minsta behörighet – det saknar `DELETE`-rättigheter, får bara läsa uppslagstabeller och nekas (`DENY`) all åtkomst till `Journalanteckning`. Journaler ska enbart hanteras av veterinärer via rollen `TassenVeterinarRoll`.
- **Inga hårdkodade lösenord:** Lösenordet till `TassenAppLogin` slumpas fram när `04_security.sql` körs och sparas aldrig i repot. I en riktig applikation ska anslutningssträngen hämtas från miljövariabler eller en hemlighetshanterare.
- **Skydd mot SQL-injektion:** Applikationen som pratar med databasen bör alltid använda parameteriserade frågor (prepared statements) så att användarindata aldrig tolkas som körbar SQL-kod.

## Reflektion (VG)

### Krav och databasregler
Målet har varit att lägga så många affärsregler som möjligt direkt i databasen med hjälp av `PK`, `FK`, `UNIQUE` och `CHECK`. Det gör att datan förblir korrekt oavsett vilken applikation som skriver till den. Två regler garanteras dock inte helt på databasnivå: att varje genomfört besök måste ha en journalanteckning, samt att man inte tekniskt stoppar en journal från att skapas på ett avbokat besök.

### Designval: Egen tabell för besöksstatus
Jag vägde tre alternativ mot varandra: en `BIT`-kolumn (t.ex. `Avbokad`), en textkolumn med `CHECK`, eller en separat tabell. En `BIT` klarar inte av att skilja mellan "Bokad" och "Genomförd". En textkolumn ger enklare frågor, men en egen tabell (`Besoksstatus`) gör det lättare att lägga till nya statusar i framtiden utan att ändra tabellstrukturen. Nackdelen är att det krävs en extra `JOIN` i frågorna.

### Risk: Överlappande tider och avbokningar
`UNIQUE (VeterinarId, Starttid)` uppfyller casets grundkrav, men det stoppar inte överlappande besök (t.ex. 09:00–10:00 och 09:30–10:00). En annan nackdel är att ett avbokat besök fortfarande blockerar sin starttid.

### Prestanda och index
Jag har lagt till index på de främmande nycklar som används mest i `JOIN`-villkor. Att lägga till fler index i förebyggande syfte kan göra skrivningar (`INSERT`/`UPDATE`) långsammare, så fler index bör bara läggas till om faktiska exekveringsplaner visar ett behov.

### Vad jag skulle förbättra i nästa steg
I en skarp version skulle jag hantera bokningar via en lagrad procedur (stored procedure) som kontrollerar tidskrockar/överlapp inom en transaktion. Jag skulle också ersätta det unika indexet med ett filtrerat index som ignorerar avbokade besök, samt bygga ut modellen med en betalningstabell och audit-loggning för att spåra vem som läser journalanteckningar.
