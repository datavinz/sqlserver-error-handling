# Standard Error Handling per T-SQL

Modello di stored procedure che rende prevedibile l'esito di ogni esecuzione: o tutto il lavoro va a buon fine, o viene annullato per intero, l'errore viene notificato via mail e risale al chiamante con i suoi dati originali.

Fa parte del track **SQL Server Native**: soluzioni costruite solo con il motore SQL Server, T-SQL e SQL Server Agent, senza strumenti esterni.

## In breve

| | |
|---|---|
| **Cosa fa** | Struttura standard di una procedura: transazione, controllo degli oggetti, gestione dell'errore, mail opzionale, rilancio |
| **Quando usarla** | Procedure di caricamento eseguite da un job di SQL Server Agent, senza nessuno che guardi l'esecuzione |
| **Tecniche** | `TRY/CATCH`, `SET XACT_ABORT ON`, `;THROW`, controllo con `OBJECT_ID`, `sp_send_dbmail` |
| **Requisiti** | SQL Server 2019 o successivo; Database Mail solo per la notifica |
| **Licenza** | [The Unlicense](LICENSE): uso libero, senza obbligo di citazione |

## Il problema

Una procedura eseguita di notte da un job può fallire a metà. Senza una gestione esplicita degli errori succedono tre cose spiacevoli:

- **dati parziali**: alcune istruzioni sono state eseguite e altre no;
- **transazioni rimaste aperte**: alcuni errori interrompono l'istruzione ma non la transazione, che resta aperta e blocca altre sessioni;
- **errori silenziosi o poco chiari**: il job fallisce con un messaggio che non dice dove, oppure non fallisce affatto.

`TRY/CATCH` da solo non basta. Il motore lascia creare procedure che usano tabelle non ancora esistenti (*deferred name resolution*) e, quando la tabella manca davvero, l'errore nasce in fase di compilazione dell'istruzione: il `CATCH` della stessa procedura non lo intercetta.

## Come funziona

Ogni procedura segue lo stesso schema, da copiare dal [modello](template/Nome_Procedura_Etl.sql):

1. **Avvio:** `SET XACT_ABORT, NOCOUNT ON`.
2. **TRY:** apertura della transazione e controllo che gli oggetti usati esistano; se ne manca uno, la procedura solleva un errore proprio prima di toccarlo.
3. **Logica di caricamento** e `COMMIT`.
4. **CATCH:** `ROLLBACK` se c'è una transazione aperta, costruzione di un messaggio con procedura, riga e numero dell'errore, mail se `@InvioMail = 1`, rilancio dell'errore con `;THROW`.

Il diagramma segue un'esecuzione dall'alto: il ramo di sinistra è quello riuscito, quello di destra la gestione dell'errore.

```mermaid
flowchart TB
    A(["SET XACT_ABORT, NOCOUNT ON"]) --> B["TRY: BEGIN TRANSACTION"]
    B --> C{"Oggetti presenti?"}
    C -- sì --> D["Logica di caricamento"]
    C -- no --> E["RAISERROR"]
    D -- ok --> F(["COMMIT"])
    D -- errore --> G["CATCH: ROLLBACK<br/>e messaggio di errore"]
    E --> G
    G --> H{"@InvioMail = 1?"}
    H -- sì --> I["sp_send_dbmail"]
    H -- no --> J(["THROW al chiamante"])
    I --> J
```

Lo schema mostra dove si trovano gli oggetti coinvolti e in che verso passano chiamata, errore e mail.

```text
┌──────────────────────────────────────────────────────────────┐
│ Istanza SQL Server                                           │
│                                                              │
│   ┌──────────────────────────────────────────────────────┐   │
│   │ SQL Server Agent                                     │   │
│   │ job, step T-SQL: EXEC procedura @InvioMail = 1       │   │
│   └────────┬────────────────────────────────────▲────────┘   │
│            │ EXEC                        ;THROW │            │
│   ┌────────▼────────────────────────────────────┴────────┐   │
│   │ Database applicativo                                 │   │
│   │ procedura dal modello, tabelle di destinazione       │   │
│   └────────┬─────────────────────────────────────────────┘   │
│            │ sp_send_dbmail, solo se @InvioMail = 1          │
│   ┌────────▼─────────────────────────────────────────────┐   │
│   │ msdb: Database Mail, profilo {{PROFILO_MAIL}}        │   │
│   └────────┬─────────────────────────────────────────────┘   │
└────────────┼─────────────────────────────────────────────────┘
             ▼
       mail a {{EMAIL_UTENTE}}
```

## Esempio d'uso

`Insert_Data_1` inserisce una riga in una tabella con colonne `NOT NULL`. Con un valore `NULL` l'inserimento fallisce:

```sql
EXEC Insert_Data_1 @P_a = 9, @P_b = NULL, @InvioMail = 1;
```

La transazione viene annullata, la mail riporta il messaggio formattato e l'errore originale risale al chiamante:

```text
* [Insert_Data_1], Line 13. Error_nr. 515: Cannot insert the value NULL into column 'b', ...

Msg 515, Level 16, State 2, Procedure Insert_Data_1, Line 13
Cannot insert the value NULL into column 'b', ...
```

Nelle procedure di esempio l'invio della mail è commentato e il testo viene stampato con `PRINT`, così gli esempi funzionano anche senza Database Mail. Altri esempi in [`examples/`](examples/).

## Note tecniche

**Perché `SET XACT_ABORT ON`.** Senza questa opzione il comportamento dipende dall'errore: alcuni annullano la transazione, altri interrompono solo l'istruzione e lasciano proseguire l'esecuzione. Con `XACT_ABORT` quasi tutti gli errori hanno lo stesso effetto: dentro un `TRY` il controllo passa al `CATCH` e la transazione può solo essere annullata. Un comportamento solo, quindi un solo modo di gestirlo.

**Perché controllare gli oggetti con `OBJECT_ID`.** Un errore di compilazione dovuto a un oggetto mancante non viene intercettato dal `CATCH` della stessa procedura, ma solo da un livello superiore. Il controllo preventivo (`IF OBJECT_ID('dbo.Tabella', 'U') IS NOT NULL`) fa sì che l'istruzione con l'oggetto mancante non venga mai compilata: al suo posto un `RAISERROR` di severità 16 solleva un errore normale, che il `CATCH` gestisce come gli altri. Per gli oggetti di un altro database il modello usa le viste di sistema `sys.tables` e `sys.views` di quel database.

**Perché `;THROW` per rilanciare.** `THROW` senza parametri, dentro il `CATCH`, rilancia l'errore che ha attivato il blocco con i suoi dati originali: numero, severità, stato, procedura e riga. Il job o la procedura chiamante vedono l'errore vero, e il passo del job risulta fallito. Il punto e virgola iniziale serve perché `THROW` richiede che l'istruzione precedente sia terminata.

**Perché `IF @@TRANCOUNT > 0` prima del `ROLLBACK`.** L'errore può nascere prima di `BEGIN TRANSACTION` o dopo un `ROLLBACK` già avvenuto; un `ROLLBACK` senza transazione aperta genererebbe un secondo errore che nasconderebbe il primo.

**Perché un messaggio formattato.** `ERROR_PROCEDURE()`, `ERROR_LINE()` e `ERROR_NUMBER()` vengono uniti al testo dell'errore in una riga che dice subito dove guardare, usata nel corpo della mail. Il messaggio inizia con un asterisco e il controllo `IF @ErrMsg NOT LIKE '*%'` evita di formattare due volte un messaggio che arriva già formattato. Poiché il rilancio con `THROW` riporta l'errore originale, nelle chiamate annidate ogni livello ricostruisce la stessa riga dagli stessi dati.

**Perché `@InvioMail`, con valore predefinito 0.** Un'esecuzione manuale non manda mail; il job passa `@InvioMail = 1`. Quando una procedura ne chiama un'altra che ha a sua volta la gestione della mail, l'invio si lascia a un solo livello, quello della sottoprocedura, per non ricevere due mail per lo stesso errore.

## Limiti

- **Funzioni definite dall'utente:** non ammettono `TRY/CATCH` né `RAISERROR`, quindi il modello non si applica.
- **Errori non intercettabili:** errori di sintassi, errori con severità da 20 in su (chiudono la connessione), timeout del client.
- **Controllo degli oggetti:** verifica che tabelle e viste esistano, non che abbiano le colonne attese.
- **Transazioni annidate:** il `ROLLBACK` di una procedura chiamata dentro una transazione esterna annulla anche il lavoro del chiamante.
- **`INSERT ... EXEC`** e **deadlock (errore 1205):** il modello non prevede casi dedicati né tentativi ripetuti.
- **Campi della mail:** oggetto, istanza e passaggio del job si impostano a mano in ogni procedura (campi segnati con `* SETTARE`).

## Struttura

```text
sqlserver-error-handling/
├── README.md
├── LICENSE
├── .gitignore
├── template/        modello di procedura da copiare
├── install/         tabella e procedure di esempio, in ordine di esecuzione
└── examples/        esecuzioni con errore e risultato atteso
```

## Come provarla

1. Su un'istanza di test, sostituire negli script i placeholder `{{NOME}}` con i valori dell'ambiente (tabella seguente).
2. Selezionare un database di prova ed eseguire in ordine di nome gli script di [`install/`](install/): creano la tabella e le due procedure di esempio. Gli script non contengono `USE` e non creano database: lavorano nel database selezionato.
3. Eseguire un esempio di [`examples/`](examples/).
4. Per provare l'invio reale della mail, togliere il commento al blocco `sp_send_dbmail` nelle procedure di esempio (serve Database Mail configurato).

| Placeholder | Significato | Esempio |
|---|---|---|
| `{{PROFILO_MAIL}}` | Nome del profilo di Database Mail usato per l'invio (`@profile_name`) | `DBMail_Notifiche` |
| `{{EMAIL_UTENTE}}` | Indirizzo email dell'utente | `utente01@example.com` |

## Crediti e licenza

**Autore:** vsupino

Distribuito con licenza The Unlicense, cioè nel pubblico dominio: vedere il file [LICENSE](LICENSE).
