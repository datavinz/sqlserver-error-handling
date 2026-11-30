/* ================================================================================
   Scopo        : Esecuzione di Insert_Data_2, che legge da una tabella inesistente:
                  il controllo con OBJECT_ID solleva l'errore dentro il TRY, al posto
                  dell'errore di compilazione che il CATCH non intercetterebbe
   Database     : quello in cui sono stati eseguiti gli script di install/
   Prerequisiti : script di install/ eseguiti in ordine; dbo.Tabella_non_creata assente
   Effetti      : Nessuno: la transazione viene annullata
   ================================================================================ */
EXEC Insert_Data_2 @InvioMail = 1

-- Risultato atteso, verificato in esecuzione (su un'istanza in un'altra lingua cambia solo il testo dei messaggi):
/*
	-- Mail (stampata con PRINT)
		Riscontrato un errore nel processo.
		Nome Object: Insert_Data
		Data e Ora dell'Errore: <data e ora dell'esecuzione>
		Passaggio Job: Exec_Insert_Data_2
		Istanza: XXX.XXX.XX.XXX
		* [Insert_Data_2], Line 20. Error_nr. 50000: OBJECT inesistente.

	-- Messages
		Msg 50000, Level 16, State 1, Procedure Insert_Data_2, Line 20
		OBJECT inesistente.
*/
