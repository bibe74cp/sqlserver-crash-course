# Introduzione a heap, indici e operatori di accesso

## Obiettivo

Prima di parlare di **parameter sniffing** bisogna capire come SQL Server può raggiungere le righe di una tabella. Il motore non sceglie un piano soltanto in base alla forma della query: stima quante righe dovra leggere e confronta il costo di strategie diverse.

In questa introduzione useremo una tabella `Orders` e distingueremo:

- **heap**;
- **indice clustered**;
- **indice nonclustered** (spesso chiamato semplicemente indice);
- **Index Scan**;
- **Key Lookup**.

La domanda guida e': **dove sono le righe e quante pagine deve leggere SQL Server per trovarle?**

---

## 1. Heap

Un **heap** e' una tabella che non possiede un indice clustered.

### Come sono memorizzate le righe

- Le righe risiedono nelle pagine dati della tabella.
- Le pagine non sono ordinate secondo una chiave logica utile alla ricerca.
- SQL Server mantiene le informazioni di allocazione tramite strutture come le IAM (Index Allocation Map), ma questo non significa che le righe siano ordinate per `OrderID`, data o un'altra colonna.
- Se una riga aggiornata non entra piu' nella sua pagina, SQL Server puo' creare una **forwarding pointer**: la posizione originale contiene un riferimento alla nuova posizione.

### Conseguenze

Per trovare tutte le righe che soddisfano un predicato, senza un indice adatto, il motore deve normalmente visitare le pagine della tabella: il piano mostra un **Table Scan**.

Un heap non e' automaticamente sbagliato. Puo' essere adatto a:

- tabelle di staging caricate e poi svuotate;
- dati temporanei;
- tabelle molto piccole, dove il costo di una scansione e' trascurabile.

Per una tabella operativa consultata frequentemente, pero', l'assenza di un access path ordinato rende piu' difficile fare letture selettive e puo' amplificare i costi degli aggiornamenti con forwarding pointer.

> Nota: "heap" descrive l'organizzazione della tabella, non significa che ogni query debba essere lenta. Su poche pagine, una scansione puo' essere la scelta migliore.

---

## 2. Indice clustered

Un **indice clustered** e' una struttura B+-tree in cui il livello foglia contiene le righe della tabella. La tabella, quindi, non e' un heap.

### Struttura

- I livelli superiori contengono chiavi e puntatori per guidare la ricerca.
- Il livello foglia contiene i dati della riga e le pagine sono collegate in ordine di chiave.
- La chiave clustered determina l'ordine logico delle righe nel livello foglia.
- Una tabella puo' avere un solo indice clustered, perche' i dati non possono essere ordinati fisicamente in due modi contemporaneamente.

Esempio:

```sql
CREATE CLUSTERED INDEX CX_Orders_OrderID
ON dbo.Orders(OrderID);
```

### Cosa significa "ordine"

L'ordine del clustered index e' soprattutto un **ordine logico della struttura**. Non e' una garanzia che ogni pagina sia sempre contigua sul disco. Inserimenti, cancellazioni e aggiornamenti possono causare page split e frammentazione.

### Vantaggi

- Ricerca efficiente della riga tramite la chiave clustered: **Clustered Index Seek**.
- Letture per intervallo efficienti, ad esempio `OrderID BETWEEN 1000 AND 2000`.
- Possibilita' di leggere le righe in ordine di chiave senza un sort aggiuntivo, quando il piano lo consente.
- Il clustered key viene normalmente usato come riferimento dagli indici nonclustered.

### Scelta della chiave

In genere e' preferibile una chiave:

- stretta, per ridurre la dimensione di tutti gli indici nonclustered;
- stabile, che non cambi spesso;
- unica o quasi unica;
- crescente, come una colonna `IDENTITY`, per limitare gli inserimenti casuali e i page split.

Il clustered index non rende automaticamente ogni query veloce: se il predicato non e' selettivo o restituisce molte righe, una **Clustered Index Scan** puo' essere meno costosa di molti seek.

---

## 3. Indice nonclustered

Un **indice nonclustered** e' una struttura separata dai dati della tabella. Ha una propria B+-tree e al livello foglia contiene almeno:

- le colonne della chiave dell'indice;
- un riferimento alla riga completa, chiamato locator o bookmark;
- eventuali colonne aggiuntive definite con `INCLUDE`.

Esempio:

```sql
CREATE NONCLUSTERED INDEX IX_Orders_Status
ON dbo.Orders(Status)
INCLUDE (OrderDate, Amount);
```

Questo indice ordina le chiavi per `Status`, non l'intera tabella.

### Come viene identificata la riga

- Se la tabella ha un clustered index, il locator contiene la chiave clustered.
- Se la tabella e' un heap, il locator e' un RID, cioe' un identificatore della posizione fisica della riga.

Gli indici nonclustered sono utili per filtrare, unire o ordinare i dati senza leggere tutta la tabella. Hanno pero' un costo:

- occupano spazio aggiuntivo;
- devono essere mantenuti durante `INSERT`, `UPDATE` e `DELETE`;
- un indice troppo largo aumenta I/O, memoria e tempo di manutenzione.

### Indice covering

Un indice e' **covering** per una query quando contiene tutte le colonne necessarie al piano: colonne usate nei predicati e colonne restituite dal `SELECT`.

```sql
CREATE NONCLUSTERED INDEX IX_Orders_Status_Covering
ON dbo.Orders(Status)
INCLUDE (OrderID, CustomerID, OrderDate, Amount);
```

Se l'indice copre la query, SQL Server puo' fermarsi all'indice e non deve recuperare la riga dalla struttura base. Questo elimina il lookup, ma non significa che aggiungere sempre colonne in `INCLUDE` sia corretto: l'indice va bilanciato con il costo delle scritture.

---

## 4. Scan e seek: cosa legge davvero il piano

### Seek

Un **seek** usa l'ordine dell'indice per arrivare direttamente a una porzione della struttura. E' efficace quando il predicato e' abbastanza selettivo e l'indice e' compatibile con la ricerca.

Un seek non significa necessariamente "poche righe". Un intervallo ampio puo' iniziare con un seek e poi leggere una grande parte delle pagine foglia.

### Index Scan

Un **Index Scan** visita tutto o gran parte del livello foglia di un indice nonclustered. Puo' essere una scelta corretta quando:

- l'indice e' molto piu' piccolo della tabella;
- la query deve restituire molte righe;
- non esiste un predicato utilizzabile come chiave iniziale dell'indice;
- il costo di tanti lookup sarebbe superiore a quello della scansione.

Per una tabella con clustered index, la lettura completa dei dati appare come **Clustered Index Scan**. Per un heap appare come **Table Scan**. Nei discorsi informali si sente spesso "index scan" per indicare una lettura estesa, ma nel piano e' importante distinguere i due operatori.

### Scan non significa sempre problema

La regola "seek buono, scan cattivo" e' troppo semplicistica. Il confronto corretto e':

- quante pagine devono essere lette;
- quante righe vengono restituite;
- quanto e' selettivo il predicato;
- quanto costa il percorso completo, inclusi eventuali lookup;
- se i dati sono gia' in cache;
- quali cardinalita' e statistiche ha usato l'ottimizzatore.

---

## 5. Key Lookup

Il **Key Lookup** recupera dalla struttura clustered le colonne che un indice nonclustered non contiene.

Percorso tipico:

```text
Index Seek su IX_Orders_Status
        |
        +--> Key Lookup sul clustered index
```

Supponiamo che la query sia:

```sql
SELECT OrderID, CustomerID, OrderDate, Amount
FROM dbo.Orders
WHERE Status = @Status;
```

Se `IX_Orders_Status` contiene soltanto `Status`, il seek trova le chiavi delle righe interessate, ma non tutti i valori richiesti dal `SELECT`. SQL Server deve quindi fare un lookup per ogni riga candidata.

### Perche' puo' diventare costoso

Un singolo lookup puo' essere economico. Migliaia di lookup, spesso eseguiti con un Nested Loops, possono invece produrre molti accessi casuali alle pagine.

Il piano puo' cambiare quando aumenta il numero di righe attese:

- poche righe: `Index Seek + Key Lookup` puo' essere la scelta migliore;
- molte righe: una `Clustered Index Scan` puo' leggere le pagine in modo piu' efficiente.

### Come ridurre i lookup

1. Creare un indice covering con `INCLUDE`, se il carico di lettura lo giustifica.
2. Ridurre le colonne richieste: evitare `SELECT *` quando non serve.
3. Verificare il predicato e la selettivita' reale.
4. Non eliminare il lookup a qualunque costo: un indice enorme puo' peggiorare le scritture e la memoria disponibile.

Su una tabella heap l'operatore equivalente e' normalmente un **RID Lookup**, non un Key Lookup.

---

## 6. Collegamento con il parameter sniffing

Il **parameter sniffing** nasce quando una stored procedure viene compilata usando il valore di un parametro della prima esecuzione. L'ottimizzatore usa quel valore, insieme alle statistiche, per stimare la cardinalita' e scegliere il piano.

Esempio concettuale:

```sql
CREATE OR ALTER PROCEDURE dbo.GetOrdersByStatus
    @Status varchar(20)
AS
SELECT OrderID, CustomerID, OrderDate, Amount, Status
FROM dbo.OrdersForSniffing
WHERE Status = @Status;
```

Supponiamo che la distribuzione sia molto sbilanciata:

- `Cancelled`: 100 righe;
- `Pending`: 1.000 righe;
- `Completed`: 45.000 righe.

Se la prima compilazione avviene per `Cancelled`, il piano puo' preferire:

```text
Index Seek su Status
        |
        +--> Key Lookup per le colonne restanti
```

Lo stesso piano riutilizzato per `Completed` potrebbe eseguire decine di migliaia di lookup, anche se per quel valore sarebbe piu' conveniente una scansione.

Il problema non e' che il seek sia sempre sbagliato. Il problema e' che **un piano ottimizzato per una cardinalita' puo' essere inadatto per un'altra cardinalita'**.

### Cosa osservare nella demo

Nel progetto `SQL_Performance_Demo/09_Parameter_Sniffing.sql` si possono confrontare:

- il valore usato nella prima compilazione;
- il piano riutilizzato nelle esecuzioni successive;
- righe stimate e righe effettive;
- `STATISTICS IO` e `STATISTICS TIME`;
- il passaggio da seek + lookup a scan, quando cambia la distribuzione.

La soluzione non e' aggiungere indici alla cieca: bisogna prima capire quale access path il piano ha scelto e per quale stima.

---

## 7. Esempio guidato per il relatore

Usare questo schema durante la spiegazione:

```text
Tabella senza clustered index -> heap -> Table Scan
Tabella con clustered index   -> dati nel clustered leaf level
Indice nonclustered            -> ricerca delle chiavi
Indice non covering             -> Key Lookup per i dati mancanti
Molte righe                    -> lo scan puo' costare meno
Distribuzione variabile        -> piani diversi possono essere ottimali
```

Domande da fare davanti al piano:

1. Qual e' la struttura di base: heap o clustered index?
2. Quale indice sta usando l'operatore?
3. Il predicato consente un seek o richiede una scansione?
4. L'indice contiene tutte le colonne necessarie?
5. C'e' un Key Lookup? Quante volte viene eseguito?
6. Le righe stimate sono vicine alle righe effettive?
7. Il piano e' stato compilato per un valore molto diverso da quello corrente?

---

# Slide da esporre

## Slide 1 - Perche' parlare di strutture e operatori

**Titolo:** Prima del parameter sniffing: come SQL Server legge i dati

**Contenuto:**

- La stessa query puo' avere piani diversi.
- Il piano dipende da dati, statistiche e cardinalita' stimata.
- Un piano sceglie tra seek, scan e lookup.
- Obiettivo: capire dove SQL Server deve andare a leggere.

**Messaggio da dire:**

> Prima di discutere se un piano e' buono o cattivo, dobbiamo sapere quale struttura sta leggendo e quante righe prevede di trovare.

---

## Slide 2 - Heap

**Titolo:** Heap: una tabella senza clustered index

**Contenuto:**

- Righe memorizzate nelle pagine dati senza un ordine di ricerca.
- Accesso completo tipico: `Table Scan`.
- Possibili forwarding pointer dopo aggiornamenti che spostano una riga.
- Utile soprattutto per staging e dati temporanei.

**Messaggio da dire:**

> Un heap non e' sempre un errore, ma non offre da solo un percorso ordinato per trovare rapidamente un sottoinsieme di righe.

---

## Slide 3 - Indice clustered

**Titolo:** Clustered index: i dati al livello foglia

**Contenuto:**

- Struttura B+-tree.
- Un solo clustered index per tabella.
- Il livello foglia contiene le righe della tabella.
- Supporta seek e letture per intervallo.
- Una lettura completa appare come `Clustered Index Scan`.

**Messaggio da dire:**

> Il clustered index non e' un indice separato dalla tabella: il livello foglia e' la tabella organizzata secondo la chiave clustered.

---

## Slide 4 - Indice nonclustered

**Titolo:** Indice nonclustered: una mappa separata

**Contenuto:**

- Struttura separata, ordinata secondo le colonne chiave.
- La foglia contiene chiave e riferimento alla riga.
- Con clustered index: riferimento alla clustered key.
- Con heap: riferimento RID.
- `INCLUDE` puo' rendere l'indice covering.

**Esempio da mostrare:**

```sql
CREATE NONCLUSTERED INDEX IX_Orders_Status
ON dbo.Orders(Status)
INCLUDE (OrderDate, Amount);
```

**Messaggio da dire:**

> Un indice nonclustered e' una scorciatoia: trova rapidamente le chiavi, ma potrebbe non contenere tutti i dati richiesti dalla query.

---

## Slide 5 - Scan e seek

**Titolo:** Scan non significa sempre piano sbagliato

**Contenuto:**

| Operatore | Cosa legge |
|---|---|
| `Table Scan` | Tutte le pagine di un heap |
| `Clustered Index Scan` | Gran parte o tutto il clustered index |
| `Index Scan` | Gran parte o tutto un nonclustered index |
| `Index Seek` | Una porzione individuata dalla chiave |

- Conta il numero di pagine e righe, non solo il nome dell'operatore.
- Molte righe possono rendere lo scan piu' conveniente.

**Messaggio da dire:**

> La domanda non e' "vedo uno scan?", ma "quale percorso legge meno dati per questa cardinalita'?".

---

## Slide 6 - Key Lookup

**Titolo:** Il costo nascosto dopo un seek

**Contenuto:**

```text
Index Seek -> Key Lookup -> righe complete
```

- L'indice trova le righe, ma non contiene tutte le colonne.
- Il lookup recupera i dati dal clustered index.
- Poche righe: spesso accettabile.
- Molte righe: tanti lookup possono costare piu' di uno scan.
- Indice covering: possibile alternativa, con costo di manutenzione.

**Messaggio da dire:**

> Il lookup non e' un errore in se'. Diventa un problema quando la stima porta a ripeterlo per una grande quantita' di righe.

---

## Slide 7 - La scelta cambia con la cardinalita'

**Titolo:** Pochi risultati e molti risultati richiedono strategie diverse

**Contenuto:**

| Cardinalita' attesa | Piano plausibile |
|---|---|
| Poche righe | `Index Seek + Key Lookup` |
| Molte righe | `Clustered Index Scan` |
| Query coperta dall'indice | `Index Seek` senza lookup |

- Il costo dipende dalle pagine da leggere.
- Le statistiche aiutano a stimare la cardinalita'.
- Una distribuzione sbilanciata rende piu' visibile la differenza.

**Messaggio da dire:**

> Il piano migliore per 100 righe puo' essere molto diverso dal piano migliore per 45.000 righe.

---

## Slide 8 - Collegamento con parameter sniffing

**Titolo:** Un piano valido per un parametro puo' fallire per un altro

**Contenuto:**

```text
Prima compilazione: Status = 'Cancelled' (100 righe)
    -> Seek + Key Lookup

Esecuzione successiva: Status = 'Completed' (45.000 righe)
    -> stesso piano riutilizzato
    -> lookup ripetuti e costo elevato
```

- Il parametro iniziale viene "annusato" in compilazione.
- Il piano puo' essere riutilizzato.
- Distribuzioni diverse richiedono cardinalita' e access path diversi.
- Confrontare sempre stime, righe effettive, I/O e tempo.

**Messaggio da dire:**

> Il parameter sniffing non crea un operatore nuovo: rende evidente che un piano scelto per una distribuzione puo' non essere adatto a un'altra.

---

## Slide 9 - Demo e checklist

**Titolo:** Come leggere il piano durante la demo

**Contenuto:**

1. La tabella e' heap o ha un clustered index?
2. Quale indice viene usato?
3. Vediamo seek o scan? Perche'?
4. Esiste un Key Lookup e quante esecuzioni ha?
5. Le righe stimate corrispondono alle effettive?
6. Il primo parametro ha influenzato il piano?
7. Cosa dicono `STATISTICS IO` e `STATISTICS TIME`?

**Demo suggerita:**

- Eseguire `09_Parameter_Sniffing.sql` con piano effettivo attivo.
- Svuotare la cache solo nell'ambiente di test.
- Compilare prima per `Cancelled`, poi eseguire per `Completed`.
- Confrontare piano, logical reads e CPU time.

**Chiusura da dire:**

> Capire heap, clustered index, nonclustered index, scan e lookup permette di leggere il sintomo; il parameter sniffing spiega perche' lo stesso piano puo' diventare inadatto quando cambia il valore del parametro.
